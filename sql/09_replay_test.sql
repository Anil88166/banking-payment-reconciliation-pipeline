-- Replay simulation: execute ONCE after a fresh 01_start.sql and Snapshot 2 test.
-- This intentionally increases raw rows; it is not an idempotent ingestion script.
-- Rerun 08_snapshot_2.sql afterwards, not this file.
BEGIN;
INSERT INTO ledger_raw SELECT * FROM ledger_raw WHERE batch_id = 2;
INSERT INTO partner_raw SELECT * FROM partner_raw WHERE batch_id = 2;
COMMIT;

SELECT batch_id, COUNT(*) AS raw_count FROM ledger_raw GROUP BY batch_id ORDER BY batch_id;
SELECT batch_id, COUNT(*) AS raw_count FROM partner_raw GROUP BY batch_id ORDER BY batch_id;
-- Expected after one replay: ledger 7/6; partner 5/6.
-- Export 08_snapshot_2.sql output to outputs/report_after_retry.csv.
-- PowerShell: py checks/check_report.py 2 outputs/report_after_retry.csv
