-- Diagnostics for both loaded batches (including replay copies, if present).
-- Run statements individually after 01_start.sql.
-- Quarantine candidates: preserve source fields and explicit reason.
-- These SELECTs do not persist rejected rows.
SELECT *, 'LEDGER' AS source_system,
       CASE WHEN amount_inr IS NULL THEN 'NULL_AMOUNT'
            WHEN amount_inr = 0 THEN 'ZERO_AMOUNT'
            WHEN amount_inr < 0 THEN 'NEGATIVE_AMOUNT' END AS rejection_reason
FROM ledger_raw WHERE amount_inr <= 0 OR amount_inr IS NULL;
SELECT *, 'PARTNER' AS source_system,
       CASE WHEN amount_inr IS NULL THEN 'NULL_AMOUNT'
            WHEN amount_inr = 0 THEN 'ZERO_AMOUNT'
            WHEN amount_inr < 0 THEN 'NEGATIVE_AMOUNT' END AS rejection_reason
FROM partner_raw WHERE amount_inr <= 0 OR amount_inr IS NULL;

-- Exact repeated source records, excluding delivery batch from identity.
-- COUNT(*) - 1 counts excess copies, not all records in a duplicate group.
SELECT event_id, payment_id, updated_at, seq, status, amount_inr,
       COUNT(*) AS delivery_count, COUNT(*) - 1 AS duplicate_count
FROM ledger_raw GROUP BY event_id, payment_id, updated_at, seq, status, amount_inr
HAVING COUNT(*) > 1 ORDER BY payment_id;
SELECT line_id, payment_id, updated_at, seq, amount_inr,
       COUNT(*) AS delivery_count, COUNT(*) - 1 AS duplicate_count
FROM partner_raw GROUP BY line_id, payment_id, updated_at, seq, amount_inr
HAVING COUNT(*) > 1 ORDER BY payment_id;

-- Conflicting business payloads for identical version keys (NULL-aware).
SELECT payment_id, updated_at, seq,
       COUNT(DISTINCT ROW(amount_inr, status)) AS payload_versions
FROM ledger_raw GROUP BY payment_id, updated_at, seq
HAVING COUNT(DISTINCT ROW(amount_inr, status)) > 1;
SELECT payment_id, updated_at, seq,
       COUNT(DISTINCT ROW(amount_inr)) AS payload_versions
FROM partner_raw GROUP BY payment_id, updated_at, seq
HAVING COUNT(DISTINCT ROW(amount_inr)) > 1;
