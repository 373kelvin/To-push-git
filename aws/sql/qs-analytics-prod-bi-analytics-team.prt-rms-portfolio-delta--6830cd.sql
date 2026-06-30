-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics_team.prt_rms_portfolio_delta
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics_team.prt_rms_portfolio_delta
-- fetched_at: 2026-06-30 04:59:01
--
-- ============================================================
-- PHASE 2: DAILY SCHEDULED QUERY
-- Schedule this in AWS Redshift Query Scheduler
-- Time: 4:05 PM IST (10:35 UTC) every day
-- ============================================================


-- ------------------------------------------------------------
-- STEP 1: Create temp copy of today's master
-- DROP + CREATE used instead of TRUNCATE (faster in Redshift)
-- ------------------------------------------------------------

DROP TABLE IF EXISTS analytics_team.temp_today_master;

CREATE TABLE analytics_team.temp_today_master
DISTKEY(isin)
COMPOUND SORTKEY(user_id, isin)
AS
SELECT
    ucc,
    isin,
    user_id,
    holding_quantity,
    cost_price,
    close_price,
    updated_at::TIMESTAMP AS updated_at
FROM analytics_team.rms_client_security_limit_master;


-- ------------------------------------------------------------
-- STEP 2: Compute today's changes into a temp table
-- Calculated ONCE here, then inserted into two tables below
-- DROP + CREATE faster than TRUNCATE for temp tables
-- NOTE: close_price excluded from change detection
--       (changes every day for every stock)
--       but still captured in columns for P&L reference
-- ------------------------------------------------------------

DROP TABLE IF EXISTS analytics_team.temp_daily_changes;

CREATE TABLE analytics_team.temp_daily_changes
DISTKEY(isin)
COMPOUND SORTKEY(user_id, isin)
AS
SELECT
    CURRENT_DATE                                        AS snapshot_date,
    COALESCE(t.ucc,              y.ucc)                AS ucc,
    COALESCE(t.isin,             y.isin)               AS isin,
    COALESCE(t.user_id,          y.user_id)            AS user_id,

    -- new values (0 if user fully exited)
    COALESCE(t.holding_quantity, 0)                    AS new_holding_qty,
    COALESCE(t.cost_price,       0)                    AS new_cost_price,
    COALESCE(t.close_price,      0)                    AS new_close_price,
    t.updated_at                                       AS new_updated_at,

    -- change type
    CASE
        WHEN t.user_id IS NULL                         THEN 'FULL_EXIT'
        WHEN y.user_id IS NULL                         THEN 'NEW_ENTRY'
        WHEN t.holding_quantity > y.holding_quantity   THEN 'INCREASE'
        WHEN t.holding_quantity < y.holding_quantity   THEN 'DECREASE'
        ELSE NULL
    END                                                AS change_type,

    -- old values for reference
    y.holding_quantity                                 AS old_holding_qty,
    y.cost_price                                       AS old_cost_price,
    y.close_price                                      AS old_close_price,
    y.updated_at                                       AS old_updated_at

FROM analytics_team.temp_today_master t
FULL OUTER JOIN analytics_team.prt_rms_portfolio_last_known_state y
    ON  t.user_id = y.user_id
    AND t.isin    = y.isin

WHERE
    t.user_id IS NULL                                  -- FULL EXIT: row vanished from master
    OR y.user_id IS NULL                               -- NEW ENTRY: never seen before
    OR t.holding_quantity   <> y.holding_quantity      -- quantity changed
    OR t.cost_price         <> y.cost_price;           -- cost price changed


-- ------------------------------------------------------------
-- STEP 3: Insert today's changes into delta (full history)
-- Append only — never updated, never deleted
-- ------------------------------------------------------------

INSERT INTO analytics_team.prt_rms_portfolio_delta
(
    snapshot_date,
    ucc,
    isin,
    user_id,
    new_holding_qty,
    new_cost_price,
    new_close_price,
    new_updated_at,
    change_type,
    old_holding_qty,
    old_cost_price,
    old_close_price,
    old_updated_at
)
SELECT
    snapshot_date,
    ucc,
    isin,
    user_id,
    new_holding_qty,
    new_cost_price,
    new_close_price,
    new_updated_at,
    change_type,
    old_holding_qty,
    old_cost_price,
    old_close_price,
    old_updated_at
FROM analytics_team.temp_daily_changes;


-- ------------------------------------------------------------
-- STEP 4: Refresh latest changes table with only today's data
-- DROP + CREATE to wipe previous day and load today
-- Always contains only the most recent day's changes
-- ------------------------------------------------------------

DROP TABLE IF EXISTS analytics_team.prt_rms_portfolio_latest_changes;

CREATE TABLE analytics_team.prt_rms_portfolio_latest_changes
DISTKEY(isin)
COMPOUND SORTKEY(user_id, isin)
AS
SELECT
    snapshot_date,
    ucc,
    isin,
    user_id,
    new_holding_qty,
    new_cost_price,
    new_close_price,
    new_updated_at,
    change_type,
    old_holding_qty,
    old_cost_price,
    old_close_price,
    old_updated_at
FROM analytics_team.temp_daily_changes;


-- ------------------------------------------------------------
-- STEP 5: Refresh last_known_state with today's master
-- DROP + CREATE faster than TRUNCATE + INSERT for large tables
-- ------------------------------------------------------------

DROP TABLE IF EXISTS analytics_team.prt_rms_portfolio_last_known_state;

CREATE TABLE analytics_team.prt_rms_portfolio_last_known_state
DISTKEY(isin)
COMPOUND SORTKEY(user_id, isin)
AS
SELECT
    ucc,
    isin,
    user_id,
    holding_quantity,
    cost_price,
    close_price,
    updated_at::TIMESTAMP AS updated_at
FROM analytics_team.rms_client_security_limit_master;


-- ------------------------------------------------------------
-- STEP 6: Cleanup temp tables
-- ------------------------------------------------------------

DROP TABLE IF EXISTS analytics_team.temp_today_master;
DROP TABLE IF EXISTS analytics_team.temp_daily_changes;
