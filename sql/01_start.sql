-- DAY 1 | Use a personal PostgreSQL practice database in pgAdmin.
-- Run this whole file ONCE per new Query Tool tab. Nothing permanent is created.
-- Stay in this tab. To reset, close the tab and reopen this script in a new tab.
-- Both batches load here. Views ending in _day1 show only batch 1.

CREATE TEMP TABLE ledger_raw (
    batch_id INTEGER, event_id TEXT, payment_id TEXT,
    updated_at TIMESTAMP, seq INTEGER, status TEXT, amount_inr INTEGER
);
INSERT INTO ledger_raw VALUES
    (1, 'E1', 'P101', '2026-12-20 09:00:00', 1, 'SETTLED', 500),
    (1, 'E2', 'P102', '2026-12-20 09:05:00', 2, 'SETTLED', 500),
    (1, 'E2', 'P102', '2026-12-20 09:05:00', 2, 'SETTLED', 500),
    (1, 'E3', 'P103', '2026-12-20 09:10:00', 1, 'SETTLED', 900),
    (1, 'E4', 'P104', '2026-12-20 09:15:00', 1, 'SETTLED', 700),
    (1, 'E5', 'P105', '2026-12-20 09:20:00', 1, 'PENDING', 450),
    (1, 'E6', 'P106', '2026-12-20 09:25:00', 1, 'SETTLED', -100);
INSERT INTO ledger_raw VALUES
    (2, 'E0', 'P102', '2026-12-20 08:00:00', 1, 'PENDING', 500),
    (2, 'E7', 'P105', '2026-12-20 09:20:00', 2, 'SETTLED', 450),
    (2, 'E8', 'P107', '2026-12-21 09:35:00', 1, 'SETTLED', 300);
CREATE TEMP VIEW ledger_day1 AS SELECT * FROM ledger_raw WHERE batch_id = 1;

CREATE TEMP TABLE partner_raw (
    batch_id INTEGER, line_id TEXT, payment_id TEXT,
    updated_at TIMESTAMP, seq INTEGER, amount_inr INTEGER
);
INSERT INTO partner_raw VALUES
    (1, 'L1', 'P101', '2026-12-20 10:00:00', 1, 500),
    (1, 'L1', 'P101', '2026-12-20 10:00:00', 1, 500),
    (1, 'L2', 'P102', '2026-12-20 10:05:00', 1, 500),
    (1, 'L3', 'P103', '2026-12-20 10:10:00', 1, 850),
    (1, 'L9', 'P199', '2026-12-20 10:20:00', 1, 600);
INSERT INTO partner_raw VALUES
    (2, 'L3', 'P103', '2026-12-21 09:00:00', 2, 900),
    (2, 'L4', 'P104', '2026-12-20 10:15:00', 1, 700),
    (2, 'L5', 'P105', '2026-12-21 09:20:00', 1, 450);
CREATE TEMP VIEW partner_day1 AS SELECT * FROM partner_raw WHERE batch_id = 1;

-- Expect 7 raw ledger rows and 5 raw statement rows.
SELECT 'ledger' AS source_name, COUNT(*) AS raw_rows FROM ledger_day1
UNION ALL
SELECT 'partner', COUNT(*) FROM partner_day1;

-- Now highlight and execute just ONE statement below at a time in this same tab.
-- SELECT * FROM ledger_day1 ORDER BY payment_id, updated_at;
-- SELECT * FROM partner_day1 ORDER BY payment_id, updated_at;
-- Remove the leading two dashes before running the chosen SELECT.
-- Start your own queries below. Keep the setup script separate from your answers.
