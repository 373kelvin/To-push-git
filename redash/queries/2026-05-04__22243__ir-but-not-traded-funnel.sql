-- Redash query export
-- id: 22243
-- name: IR but NOT traded funnel
-- created_at: 2026-05-04T11:28:57.268Z
-- updated_at: 2026-05-04T11:55:22.740Z
-- tags: (none)
-- categories: funnel, mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--CREATE OR REPLACE VIEW FT_Never_Traded_IR_months AS
(WITH base AS (
    SELECT 
        user_id,
        date(readiness_date)         AS readiness_date,
        date(fo_readiness_date)      AS fo_readiness_date,
        date(mtf_readiness_date)     AS mtf_readiness_date,
        date(first_trade_date)       AS first_trade_date,
        date(fo_first_trade_date)    AS fo_first_trade_date,
        date(mtf_first_trade_date)   AS mtf_first_trade_date
    FROM analytics_team.ob_data_prep_temp_with_workflow_lk1
),
-- ALL IR READY USERS
all_ir AS (
    SELECT user_id, 'EQ'  AS segment, readiness_date    AS ready_date FROM base WHERE readiness_date IS NOT NULL
    UNION ALL
    SELECT user_id, 'FO'  AS segment, fo_readiness_date AS ready_date FROM base WHERE fo_readiness_date IS NOT NULL
    UNION ALL
    SELECT user_id, 'MTF' AS segment, mtf_readiness_date AS ready_date FROM base WHERE mtf_readiness_date IS NOT NULL
),
-- IR READY BUT NOT TRADED (with trade_date for snapshot logic)
combined AS (
    SELECT user_id, 'EQ'  AS segment, readiness_date     AS ready_date, first_trade_date     AS trade_date FROM base WHERE readiness_date IS NOT NULL
    UNION ALL
    SELECT user_id, 'FO'  AS segment, fo_readiness_date  AS ready_date, fo_first_trade_date  AS trade_date FROM base WHERE fo_readiness_date IS NOT NULL
    UNION ALL
    SELECT user_id, 'MTF' AS segment, mtf_readiness_date AS ready_date, mtf_first_trade_date AS trade_date FROM base WHERE mtf_readiness_date IS NOT NULL
),
month_spine AS (
    SELECT DISTINCT date(DATE_TRUNC('month', ready_date)) AS snapshot_month
    FROM combined
    WHERE ready_date <= current_date
),
-- all IR users per snapshot month (anyone ready on or before snapshot month)
all_ir_snapshot AS (
    SELECT
        a.user_id,
        a.segment,
        a.ready_date,
        m.snapshot_month
    FROM all_ir a
    JOIN month_spine m
        ON m.snapshot_month >= DATE_TRUNC('month', a.ready_date)
),
-- not-yet-traded users per snapshot month
not_traded_snapshot AS (
    SELECT
        c.user_id,
        c.segment,
        c.ready_date,
        m.snapshot_month,
        DATE_DIFF('month', DATE_TRUNC('month', c.ready_date), m.snapshot_month) AS months_since_ready
    FROM combined c
    JOIN month_spine m
        ON m.snapshot_month >= DATE_TRUNC('month', c.ready_date)
        AND (
            c.trade_date IS NULL
            OR DATE_TRUNC('month', c.trade_date) > m.snapshot_month
        )
)
SELECT
    a.segment,
    'MONTH'                          AS period,
    a.snapshot_month                 AS period_date,
    COUNT(DISTINCT a.user_id)        AS total_ir_users,        -- all IR ready users as of that month
    COUNT(DISTINCT n.user_id)        AS ir_not_traded_ft,      -- not yet traded as of that month
    COUNT(DISTINCT CASE WHEN n.months_since_ready = 0  THEN n.user_id END) AS bucket_0,       -- ready this month, not traded
    COUNT(DISTINCT CASE WHEN n.months_since_ready = 1  THEN n.user_id END) AS bucket_1,       -- ready 1 month ago, still not traded
    COUNT(DISTINCT CASE WHEN n.months_since_ready = 2  THEN n.user_id END) AS bucket_2,       -- ready 2 months ago, still not traded
    COUNT(DISTINCT CASE WHEN n.months_since_ready >= 3 THEN n.user_id END) AS bucket_3_plus   -- ready 3+ months ago, still not traded
FROM all_ir_snapshot a
LEFT JOIN not_traded_snapshot n
    ON a.user_id = n.user_id
   AND a.segment = n.segment
   AND a.snapshot_month = n.snapshot_month
GROUP BY 1, 2, 3
ORDER BY segment, period, period_date);
