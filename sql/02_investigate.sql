-- Learning and diagnostic queries. Snapshot 1 only.
-- Run 01_start.sql once in the same session first.
-- Execute statements individually; raw join output is NOT a reconciliation report.
SELECT * FROM ledger_day1 ORDER BY payment_id, updated_at;
SELECT * FROM partner_day1 ORDER BY payment_id, updated_at;

-- Raw grain, unique payment keys and totals (duplicates included).
SELECT COUNT(*) AS raw_count, COUNT(DISTINCT payment_id) AS unique_payments,
       SUM(amount_inr) AS raw_total FROM ledger_day1;
SELECT COUNT(*) AS raw_count, COUNT(DISTINCT payment_id) AS unique_payments,
       SUM(amount_inr) AS raw_total FROM partner_day1;

-- Identify keys with multiple records. These may be duplicates or versions.
SELECT payment_id, COUNT(*) AS row_count FROM ledger_day1
GROUP BY payment_id HAVING COUNT(*) > 1 ORDER BY payment_id;
SELECT payment_id, COUNT(*) AS row_count FROM partner_day1
GROUP BY payment_id HAVING COUNT(*) > 1 ORDER BY payment_id;

-- Demonstrate raw join multiplication (not valid financial totals).
SELECT l.payment_id, l.amount_inr AS ledger_inr, p.amount_inr AS partner_inr
FROM ledger_day1 l INNER JOIN partner_day1 p ON l.payment_id = p.payment_id
ORDER BY l.payment_id;
SELECT COALESCE(l.payment_id,p.payment_id) AS payment_id,
       l.amount_inr AS ledger_inr, p.amount_inr AS partner_inr
FROM ledger_day1 l FULL OUTER JOIN partner_day1 p ON l.payment_id = p.payment_id
ORDER BY payment_id;

-- Anti-joins on raw keys, for investigation only.
SELECT l.* FROM ledger_day1 l
WHERE NOT EXISTS (SELECT 1 FROM partner_day1 p WHERE p.payment_id = l.payment_id);
SELECT p.* FROM partner_day1 p
WHERE NOT EXISTS (SELECT 1 FROM ledger_day1 l WHERE l.payment_id = p.payment_id);
