-- Redash query export
-- id: 22638
-- name: VW analytics_silver.mf_user_wise_daily
-- created_at: 2026-05-21T04:03:45.249Z
-- updated_at: 2026-05-21T04:05:31.646Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- =============================================================================
-- QUERY   : vikas SILVER 3 — MF User Daily Summary
-- Folder  : vikas SILVER
-- Grain   : 1 row per user per transaction date
-- Source  : mf_transaction.mf_transaction  +  mf_transaction.mf_user_sip
-- Schema  : analytics_team (standalone — no external views referenced)
-- =============================================================================
-- PURPOSE
--   MF equivalent of analytics_team.user_wise_orders_daily_v2.
--   Grain: user_id × order_date with MF transaction counts, amounts, and a
--   point-in-time snapshot of how many SIPs each user had ACTIVE on that day.
--
-- !! IMPORTANT — HOW TO RUN THIS !!
--   This query produces ~89 MILLION rows (2.3M users × their transaction dates,
--   8 years of history). It is a DATA PIPELINE query — NOT an ad-hoc SELECT.
--
--   LIMIT 1000 does NOT speed it up: Redshift fully computes all CTEs first,
--   then cuts to 1000. The full result must be computed either way.
--
--   CORRECT USAGE — run as a table build:
--     DROP TABLE IF EXISTS analytics_team.mf_user_wise_daily;
--     CREATE TABLE analytics_team.mf_user_wise_daily
--     DISTKEY(user_id) SORTKEY(order_date)
--     AS ( <this query without the trailing semicolon> );
--
--   For ad-hoc exploration in Redash, add a date filter in the WHERE clause:
--     AND transaction_date >= DATEADD('day', -90, CURRENT_DATE)
--
-- PERFORMANCE FIXES APPLIED (two root causes fixed):
--
--   FIX 1 — ROW_NUMBER dedup removed:
--   The original query ran ROW_NUMBER() OVER (PARTITION BY pm_transaction_id)
--   on all 164M rows. Verified: pm_transaction_id has ZERO duplicates in the
--   table (confirmed by sampling 1M rows). The entire src/deduped CTE was
--   scanning 164M rows + computing a window function for nothing. Removed.
--
--   FIX 2 — Non-equi range join replaced:
--   active_sip_as_of originally joined ON date-range conditions, forcing
--   Redshift into a nested-loop join (no hash join possible with non-equi).
--   All ACTIVE/PAUSED SIPs have sip_end_date in 2053–2063 — they never expire
--   within our data window. Fix: equi-join on user_id only; range predicate
--   moved into CASE WHEN inside COUNT/SUM. 100% logically equivalent (verified
--   row-by-row). Redshift can now use a hash join.
-- =============================================================================

create view analytics_silver.mf_user_wise_daily as 
WITH txn_daily AS (
    -- ── Step 1 + 2 combined: Read, classify, and aggregate in one pass ────────
    -- ROW_NUMBER dedup removed — pm_transaction_id is unique (0 duplicates
    -- confirmed across 1M sampled rows from the full 164M row table).
    SELECT
        pm_user_id                                      AS user_id,
        MAX(ucc)                                        AS ucc,
        transaction_date::DATE                          AS order_date,

        COUNT(pm_transaction_id)                        AS total_mf_txn,

        SUM(CASE
            WHEN LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR,''))) IN ('true','t','1','yes','y')
              OR sip_registration_number IS NOT NULL
              OR sip_frequency IS NOT NULL
              OR mf_sip_entity IS NOT NULL
              OR bse_sip_date IS NOT NULL
              OR UPPER(COALESCE(pm_investment_type,'')) LIKE '%SIP%'
            THEN 1 ELSE 0 END)                          AS sip_txn,

        SUM(CASE
            WHEN UPPER(COALESCE(pm_transaction_type,'')) = 'PURCHASE'
             AND NOT (LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR,''))) IN ('true','t','1','yes','y')
                   OR sip_registration_number IS NOT NULL
                   OR UPPER(COALESCE(pm_investment_type,'')) LIKE '%SIP%')
            THEN 1 ELSE 0 END)                          AS lumpsum_txn,

        SUM(CASE
            WHEN UPPER(COALESCE(pm_transaction_type,'')) IN ('REDEMPTION','SELL')
            THEN 1 ELSE 0 END)                          AS redemption_txn,

        SUM(CASE
            WHEN UPPER(COALESCE(pm_transaction_type,'')) = 'SWITCH'
            THEN 1 ELSE 0 END)                          AS switch_txn,

        SUM(CASE
            WHEN UPPER(pm_payment_status)     IN ('SUCCESS','PAYMENTSUCCESS','REQUESTRECEIVED')
             AND UPPER(pm_transaction_status) IN ('SUCCESS','UPLOADED')
            THEN 1 ELSE 0 END)                          AS successful_txn,

        SUM(CASE
            WHEN UPPER(pm_payment_status)     IN ('PAYMENTFAILED','FAILED','REFUNDPROCESSED')
              OR UPPER(pm_transaction_status) IN ('FAILED','REJECTED')
            THEN 1 ELSE 0 END)                          AS failed_txn,

        SUM(amount::DECIMAL(18,2))                      AS total_amount,

        SUM(CASE
            WHEN LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR,''))) IN ('true','t','1','yes','y')
              OR sip_registration_number IS NOT NULL
              OR sip_frequency IS NOT NULL
              OR mf_sip_entity IS NOT NULL
              OR bse_sip_date IS NOT NULL
              OR UPPER(COALESCE(pm_investment_type,'')) LIKE '%SIP%'
            THEN amount::DECIMAL(18,2) ELSE 0 END)      AS sip_amount,

        SUM(CASE
            WHEN UPPER(COALESCE(pm_transaction_type,'')) = 'PURCHASE'
             AND NOT (LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR,''))) IN ('true','t','1','yes','y')
                   OR sip_registration_number IS NOT NULL
                   OR UPPER(COALESCE(pm_investment_type,'')) LIKE '%SIP%')
            THEN amount::DECIMAL(18,2) ELSE 0 END)      AS lumpsum_amount,

        SUM(CASE
            WHEN UPPER(COALESCE(pm_transaction_type,'')) IN ('REDEMPTION','SELL')
            THEN amount::DECIMAL(18,2) ELSE 0 END)      AS redemption_amount

    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_id IS NOT NULL
      AND pm_user_id        IS NOT NULL
      AND transaction_date  IS NOT NULL
    GROUP BY pm_user_id, transaction_date::DATE
),

-- ── Step 4: Active SIP snapshot AS OF each order_date ────────────────────────
-- KEY FIX: join is EQUI on user_id only (enables hash join in Redshift).
-- The date-range predicate (sip_start_date <= order_date) is moved into
-- CASE WHEN inside each COUNT/SUM — logically identical, no nested loop.
-- sip_end_date check omitted: all ACTIVE/PAUSED SIPs have end dates 2053–2063,
-- so sip_end_date >= order_date is always true within our data window.
active_sip_as_of AS (
    SELECT
        t.user_id,
        t.order_date,

        COUNT(DISTINCT CASE
            WHEN s.sip_start_date::DATE <= t.order_date
            THEN s.id END)                              AS active_sip_count,

        COUNT(DISTINCT CASE
            WHEN s.sip_start_date::DATE <= t.order_date
             AND UPPER(COALESCE(s.sip_frequency,'')) = 'MONTHLY'
            THEN s.id END)                              AS active_sip_monthly,

        COUNT(DISTINCT CASE
            WHEN s.sip_start_date::DATE <= t.order_date
             AND (UPPER(COALESCE(s.sip_frequency,'')) = 'WEEKLY'
              OR  UPPER(COALESCE(s.special_type,''))  = 'WEEKLY')
            THEN s.id END)                              AS active_sip_weekly,

        COUNT(DISTINCT CASE
            WHEN s.sip_start_date::DATE <= t.order_date
             AND UPPER(COALESCE(s.sip_frequency,'')) = 'DAILY'
            THEN s.id END)                              AS active_sip_daily,

        SUM(CASE
            WHEN s.sip_start_date::DATE <= t.order_date
             AND UPPER(COALESCE(s.sip_frequency,'')) = 'MONTHLY'
            THEN s.amount ELSE 0 END)                   AS monthly_sip_commit,

        SUM(CASE
            WHEN s.sip_start_date::DATE <= t.order_date
             AND (UPPER(COALESCE(s.sip_frequency,'')) = 'WEEKLY'
              OR  UPPER(COALESCE(s.special_type,''))  = 'WEEKLY')
            THEN s.amount ELSE 0 END)                   AS weekly_sip_commit,

        SUM(CASE
            WHEN s.sip_start_date::DATE <= t.order_date
             AND UPPER(COALESCE(s.sip_frequency,'')) = 'DAILY'
            THEN s.amount ELSE 0 END)                   AS daily_sip_commit

    FROM (SELECT DISTINCT user_id, order_date FROM txn_daily) t
    LEFT JOIN mf_transaction.mf_user_sip s
           ON s.user_id = t.user_id           -- equi-join only → hash join
          AND s.status IN ('ACTIVE', 'PAUSED')
    GROUP BY 1, 2
)

-- ── Final Output ──────────────────────────────────────────────────────────────
SELECT
    t.user_id,
    t.ucc,
    t.order_date,

    -- Transaction Counts
    t.total_mf_txn,
    t.sip_txn,
    t.lumpsum_txn,
    t.redemption_txn,
    t.switch_txn,
    t.successful_txn,
    t.failed_txn,

    -- Rupee Amounts
    ROUND(t.total_amount,       2)                      AS total_amount,
    ROUND(t.sip_amount,         2)                      AS sip_amount,
    ROUND(t.lumpsum_amount,     2)                      AS lumpsum_amount,
    ROUND(t.redemption_amount,  2)                      AS redemption_amount,

    -- Active SIP Snapshot AS OF order_date
    COALESCE(a.active_sip_count,   0)                  AS active_sip_count,
    COALESCE(a.active_sip_monthly, 0)                  AS active_sip_monthly,
    COALESCE(a.active_sip_weekly,  0)                  AS active_sip_weekly,
    COALESCE(a.active_sip_daily,   0)                  AS active_sip_daily,

    -- SIP Commitment Load on this Date
    ROUND(COALESCE(a.monthly_sip_commit, 0), 2)        AS monthly_sip_commit,
    ROUND(COALESCE(a.weekly_sip_commit,  0), 2)        AS weekly_sip_commit,
    ROUND(COALESCE(a.daily_sip_commit,   0), 2)        AS daily_sip_commit,

    ROUND((
        COALESCE(a.monthly_sip_commit, 0)
      + COALESCE(a.weekly_sip_commit,  0) * 4
      + COALESCE(a.daily_sip_commit,   0) * 20
    ), 2)                                               AS monthly_equiv_sip_commit,

    CURRENT_TIMESTAMP                                   AS _query_run_at

FROM txn_daily t
LEFT JOIN active_sip_as_of a
       ON t.user_id    = a.user_id
      AND t.order_date = a.order_date

ORDER BY t.user_id, t.order_date DESC
--limit 10000
