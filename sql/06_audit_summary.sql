-- One consolidated audit query. Change max_batch from 1 to 2 for Snapshot 2/replay.
-- Reports candidate metrics and checks, even when the conflict gate would suppress output.
-- Run after 01_start.sql; this does not publish output or enforce failure.
WITH settings AS (SELECT 1 AS max_batch),
ledger_input AS (
    SELECT * FROM ledger_raw WHERE batch_id <= (SELECT max_batch FROM settings)
),
partner_input AS (
    SELECT * FROM partner_raw WHERE batch_id <= (SELECT max_batch FROM settings)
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
),
audit_metrics AS (
    SELECT
        (SELECT max_batch FROM settings) AS snapshot,
        (SELECT COUNT(*) FROM ledger_input) AS ledger_raw_count,
        (SELECT COUNT(*) FROM ledger_valid) AS ledger_valid_count,
        (SELECT COUNT(*) FROM ledger_input WHERE amount_inr <= 0 OR amount_inr IS NULL) AS ledger_rejected_count,
        (SELECT COUNT(*) FROM ledger_latest) AS ledger_latest_count,
        (SELECT COUNT(*) FROM ledger_eligible) AS ledger_eligible_count,
        (SELECT COUNT(*) FROM partner_input) AS partner_raw_count,
        (SELECT COUNT(*) FROM partner_valid) AS partner_valid_count,
        (SELECT COUNT(*) FROM partner_input WHERE amount_inr <= 0 OR amount_inr IS NULL) AS partner_rejected_count,
        (SELECT COUNT(*) FROM partner_latest) AS partner_latest_count,
        COUNT(*) AS total_payments,
        COUNT(DISTINCT payment_id) AS unique_payments,
        COUNT(CASE WHEN result = 'MATCHED' THEN 1 END) AS matched_count,
        COUNT(CASE WHEN result = 'AMOUNT_MISMATCH' THEN 1 END) AS mismatch_count,
        COUNT(CASE WHEN result = 'LEDGER_ONLY' THEN 1 END) AS ledger_only_count,
        COUNT(CASE WHEN result = 'PARTNER_ONLY' THEN 1 END) AS partner_only_count,
        COUNT(CASE WHEN result <> 'MATCHED' THEN 1 END) AS total_exceptions,
        (SELECT COUNT(*) FROM ledger_conflicts) AS ledger_conflict_count,
        (SELECT COUNT(*) FROM partner_conflicts) AS partner_conflict_count,
        (SELECT COALESCE(SUM(amount_inr),0) FROM ledger_eligible) AS ledger_eligible_total,
        (SELECT COALESCE(SUM(amount_inr),0) FROM partner_latest) AS partner_latest_total,
        COALESCE(SUM(ledger_inr),0) AS report_ledger_total,
        COALESCE(SUM(partner_inr),0) AS report_partner_total,
        COALESCE(SUM(ledger_inr),0) - COALESCE(SUM(partner_inr),0) AS net_amount_difference
    FROM reconciliation
),
audit_controls AS (
    SELECT *,
        CASE WHEN ledger_raw_count = ledger_valid_count + ledger_rejected_count
                   AND partner_raw_count = partner_valid_count + partner_rejected_count
             THEN 'PASS' ELSE 'FAIL' END AS validation_control,
        CASE WHEN total_payments = matched_count + mismatch_count + ledger_only_count + partner_only_count
             THEN 'PASS' ELSE 'FAIL' END AS classification_control,
        CASE WHEN ledger_conflict_count = 0 AND partner_conflict_count = 0
             THEN 'PASS' ELSE 'FAIL' END AS conflict_control,
        CASE WHEN total_payments = unique_payments
             THEN 'PASS' ELSE 'FAIL' END AS uniqueness_control,
        CASE WHEN ledger_eligible_count = matched_count + mismatch_count + ledger_only_count
                   AND partner_latest_count = matched_count + mismatch_count + partner_only_count
             THEN 'PASS' ELSE 'FAIL' END AS completeness_control,
        CASE WHEN ledger_eligible_total = report_ledger_total AND partner_latest_total = report_partner_total
             THEN 'PASS' ELSE 'FAIL' END AS monetary_control
    FROM audit_metrics
)
SELECT *, CASE WHEN validation_control = 'PASS' AND classification_control = 'PASS'
                    AND conflict_control = 'PASS' AND uniqueness_control = 'PASS'
                    AND completeness_control = 'PASS' AND monetary_control = 'PASS'
               THEN 'PASS' ELSE 'FAIL' END AS overall_quality_status
FROM audit_controls;
