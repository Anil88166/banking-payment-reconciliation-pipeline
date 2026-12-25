-- Snapshot 1: full recomputation through batch 1.
-- Run 01_start.sql in the same session first.
-- Conflicting versions suppress all candidate rows; inspect 04/06 for details.
-- This is a fixture report, not an enforced publication transaction.
WITH ledger_input AS (
    SELECT * FROM ledger_raw WHERE batch_id <= 1
),
partner_input AS (
    SELECT * FROM partner_raw WHERE batch_id <= 1
),
ledger_valid AS (
    SELECT * FROM ledger_input WHERE amount_inr > 0
),
partner_valid AS (
    SELECT * FROM partner_input WHERE amount_inr > 0
),
ledger_ranked AS (
    SELECT *, ROW_NUMBER() OVER (
        PARTITION BY payment_id ORDER BY updated_at DESC, seq DESC
    ) AS rn FROM ledger_valid
),
partner_ranked AS (
    SELECT *, ROW_NUMBER() OVER (
        PARTITION BY payment_id ORDER BY updated_at DESC, seq DESC
    ) AS rn FROM partner_valid
),
ledger_latest AS (
    SELECT * FROM ledger_ranked WHERE rn = 1
),
partner_latest AS (
    SELECT * FROM partner_ranked WHERE rn = 1
),
ledger_eligible AS (
    SELECT * FROM ledger_latest WHERE status = 'SETTLED'
),
ledger_conflicts AS (
    SELECT payment_id, updated_at, seq,
           COUNT(DISTINCT ROW(amount_inr, status)) AS payload_versions
    FROM ledger_input
    GROUP BY payment_id, updated_at, seq
    HAVING COUNT(DISTINCT ROW(amount_inr, status)) > 1
),
partner_conflicts AS (
    SELECT payment_id, updated_at, seq,
           COUNT(DISTINCT ROW(amount_inr)) AS payload_versions
    FROM partner_input
    GROUP BY payment_id, updated_at, seq
    HAVING COUNT(DISTINCT ROW(amount_inr)) > 1
),
reconciliation AS (
    SELECT COALESCE(l.payment_id, p.payment_id) AS payment_id,
           l.amount_inr AS ledger_inr,
           p.amount_inr AS partner_inr,
           CASE
               WHEN l.payment_id IS NULL THEN 'PARTNER_ONLY'
               WHEN p.payment_id IS NULL THEN 'LEDGER_ONLY'
               WHEN l.amount_inr = p.amount_inr THEN 'MATCHED'
               ELSE 'AMOUNT_MISMATCH'
           END AS result
    FROM ledger_eligible l FULL OUTER JOIN partner_latest p
      ON l.payment_id = p.payment_id
)
SELECT payment_id, ledger_inr, partner_inr, result
FROM reconciliation
WHERE NOT EXISTS (SELECT 1 FROM ledger_conflicts)
  AND NOT EXISTS (SELECT 1 FROM partner_conflicts)
ORDER BY payment_id;
