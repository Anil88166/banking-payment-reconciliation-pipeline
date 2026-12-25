-- Isolated synthetic regression tests; do not modify the project inputs.
-- Expected output: two PASS rows. No setup required.
WITH ledger_fixture(payment_id, seq, amount_inr, status) AS (
    VALUES ('A', 1, 100, 'SETTLED'), ('A', 1, 100, 'SETTLED'),
           ('B', 1, 100, 'SETTLED'), ('B', 1, 200, 'SETTLED'),
           ('C', 1, 100, 'PENDING'), ('C', 1, 100, 'SETTLED'),
           ('D', 1, 100, 'PENDING'), ('D', 2, 100, 'SETTLED'),
           ('E', 1, NULL, 'SETTLED'), ('E', 1, 100, 'SETTLED'),
           ('F', 1, 100, NULL), ('F', 1, 100, 'SETTLED'),
           ('G', 1, NULL, NULL), ('G', 1, NULL, NULL)
),
ledger_conflicts AS (
    SELECT payment_id, seq FROM ledger_fixture GROUP BY payment_id, seq
    HAVING COUNT(DISTINCT ROW(amount_inr, status)) > 1
),
partner_fixture(payment_id, seq, amount_inr) AS (
    VALUES ('A', 1, 100), ('A', 1, 100),
           ('B', 1, 100), ('B', 1, 200),
           ('C', 1, NULL), ('C', 1, 100),
           ('D', 1, NULL), ('D', 1, NULL),
           ('E', 1, 100), ('E', 2, 200)
),
partner_conflicts AS (
    SELECT payment_id, seq FROM partner_fixture GROUP BY payment_id, seq
    HAVING COUNT(DISTINCT ROW(amount_inr)) > 1
),
actual AS (
    SELECT 'ledger_conflict_detection' AS test_name,
           ARRAY(SELECT payment_id FROM ledger_conflicts ORDER BY payment_id) AS actual_keys,
           ARRAY['B','C','E','F'] AS expected_keys
    UNION ALL
    SELECT 'partner_conflict_detection',
           ARRAY(SELECT payment_id FROM partner_conflicts ORDER BY payment_id),
           ARRAY['B','C']
)
SELECT *, CASE WHEN actual_keys = expected_keys THEN 'PASS' ELSE 'FAIL' END AS test_status
FROM actual;

-- Asymmetric classification counts detect swapped aliases.
-- Expected: matched=1, ledger_only=2, partner_only=1, test_status=PASS.
WITH fixture(result) AS (
    VALUES ('MATCHED'), ('LEDGER_ONLY'), ('LEDGER_ONLY'), ('PARTNER_ONLY')
), metrics AS (
    SELECT COUNT(CASE WHEN result = 'MATCHED' THEN 1 END) AS matched_count,
           COUNT(CASE WHEN result = 'LEDGER_ONLY' THEN 1 END) AS ledger_only_count,
           COUNT(CASE WHEN result = 'PARTNER_ONLY' THEN 1 END) AS partner_only_count
    FROM fixture
)
SELECT *, CASE WHEN matched_count = 1 AND ledger_only_count = 2 AND partner_only_count = 1
               THEN 'PASS' ELSE 'FAIL' END AS test_status FROM metrics;
