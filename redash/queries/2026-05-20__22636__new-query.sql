-- Redash query export
-- id: 22636
-- name: New Query
-- created_at: 2026-05-20T21:16:03.965Z
-- updated_at: 2026-05-20T21:16:03.965Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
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
--   That equity table tracks: user_id, ucc, order_date, total_orders,
--   eq_orders, fo_orders, mtf_orders, mtf_etf_orders, t5_orders.
--
--   This table tracks the same concept for Mutual Funds:
--   user_id, ucc, order_date, total_mf_txn, sip_txn, lumpsum_txn,
--   redemption_txn, successful_txn, failed_txn, amounts, and critically:
--   how many SIPs were ACTIVE for each user AS OF that specific date.
--
--   The active SIP counts AS OF date are computed by joining mf_user_sip
--   using sip_start_date <= order_date AND (sip_end_date IS NULL OR
--   sip_end_date >= order_date) — giving a point-in-time SIP snapshot.
--
-- USE CASES
--   - Join to user_wise_orders_daily_v2 on user_id + order_date to get
--     a combined equity + MF daily activity view
--   - Track which days users are MF-active for MAU/MTU computation
--   - Understand the SIP commitment load a user carries on any given day
--   - Power daily dashboards for MF order flow
-- =============================================================================
-- PERFORMANCE NOTE
--   The LEFT JOIN to mf_user_sip with date-range conditions can be heavy
--   on full history. Add a transaction_date filter in the src CTE for
--   Redash / dashboard usage, e.g.:
--     WHERE transaction_date >= DATEADD('day', -90, CURRENT_DATE)
-- =============================================================================

WITH src AS (
    -- ── Step 1: Deduplicate raw transactions ─────────────────────────────────
    SELECT
        pm_transaction_id,
        pm_user_id,
        ucc,
        transaction_date::DATE                          AS order_date,
        pm_transaction_status,
        pm_payment_status,
        pm_investment_type,
        pm_transaction_type,
        amount,
        initiated_by_sip,
        sip_registration_number,
        sip_frequency,
        mf_sip_entity,
        bse_sip_date,
        ROW_NUMBER() OVER (
            PARTITION BY pm_transaction_id
            ORDER BY COALESCE(transaction_date, created_at) DESC, created_at DESC
        ) AS rn
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_id IS NOT NULL
      AND pm_user_id       IS NOT NULL
      AND transaction_date  IS NOT NULL
),

deduped AS (
    SELECT * FROM src WHERE rn = 1
),

-- ── Step 2: Classify each transaction ────────────────────────────────────────
enriched_txn AS (
    SELECT
        pm_transaction_id,
        pm_user_id                                      AS user_id,
        ucc,
        order_date,
        amount::DECIMAL(18,2)                           AS amount,

        -- SIP flag
        CASE
            WHEN LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR,''))) IN ('true','t','1','yes','y')
              OR sip_registration_number IS NOT NULL
              OR sip_frequency IS NOT NULL
              OR mf_sip_entity IS NOT NULL
              OR bse_sip_date IS NOT NULL
              OR UPPER(COALESCE(pm_investment_type,'')) LIKE '%SIP%'
            THEN TRUE ELSE FALSE
        END                                             AS is_sip,

        -- Product type
        CASE
            WHEN LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR,''))) IN ('true','t','1','yes','y')
              OR sip_registration_number IS NOT NULL
              OR UPPER(COALESCE(pm_investment_type,'')) LIKE '%SIP%'
            THEN 'SIP'
            WHEN UPPER(COALESCE(pm_transaction_type,'')) IN ('REDEMPTION','SELL')
            THEN 'REDEMPTION'
            WHEN UPPER(COALESCE(pm_transaction_type,'')) = 'SWITCH'
            THEN 'SWITCH'
            WHEN UPPER(COALESCE(pm_transaction_type,'')) = 'PURCHASE'
            THEN 'LUMPSUM'
            ELSE 'OTHER'
        END                                             AS product_type,

        -- Outcome flags
        CASE
            WHEN UPPER(pm_payment_status)     IN ('SUCCESS','PAYMENTSUCCESS','REQUESTRECEIVED')
             AND UPPER(pm_transaction_status) IN ('SUCCESS','UPLOADED')
            THEN TRUE ELSE FALSE
        END                                             AS is_successful,

        CASE
            WHEN UPPER(pm_payment_status)     IN ('PAYMENTFAILED','FAILED','REFUNDPROCESSED')
              OR UPPER(pm_transaction_status) IN ('FAILED','REJECTED')
            THEN TRUE ELSE FALSE
        END                                             AS is_failed

    FROM deduped
),

-- ── Step 3: Aggregate to user × day grain ────────────────────────────────────
txn_daily AS (
    SELECT
        user_id,
        ucc,
        order_date,

        -- Transaction counts (mirrors column naming of user_wise_orders_daily_v2)
        COUNT(pm_transaction_id)                        AS total_mf_txn,
        SUM(CASE WHEN is_sip                        THEN 1 ELSE 0 END) AS sip_txn,
        SUM(CASE WHEN product_type = 'LUMPSUM'      THEN 1 ELSE 0 END) AS lumpsum_txn,
        SUM(CASE WHEN product_type = 'REDEMPTION'   THEN 1 ELSE 0 END) AS redemption_txn,
        SUM(CASE WHEN product_type = 'SWITCH'       THEN 1 ELSE 0 END) AS switch_txn,
        SUM(CASE WHEN is_successful                 THEN 1 ELSE 0 END) AS successful_txn,
        SUM(CASE WHEN is_failed                     THEN 1 ELSE 0 END) AS failed_txn,

        -- Amount columns
        SUM(amount)                                     AS total_amount,
        SUM(CASE WHEN is_sip                        THEN amount ELSE 0 END) AS sip_amount,
        SUM(CASE WHEN product_type = 'LUMPSUM'      THEN amount ELSE 0 END) AS lumpsum_amount,
        SUM(CASE WHEN product_type = 'REDEMPTION'   THEN amount ELSE 0 END) AS redemption_amount

    FROM enriched_txn
    GROUP BY 1, 2, 3
),

-- ── Step 4: Active SIP counts AS OF each order_date ──────────────────────────
-- Logic: a SIP is "active as of date D" if:
--   sip_start_date <= D  AND  (sip_end_date IS NULL OR sip_end_date >= D)
--   AND status IN ('ACTIVE', 'PAUSED')
--
-- We join on user_id and date-range condition, then aggregate per user per day.
-- Note: ucc_id in mf_user_sip maps to ucc in mf_transaction — used as fallback.
active_sip_as_of AS (
    SELECT
        t.user_id,
        t.order_date,

        COUNT(DISTINCT s.id)                            AS active_sip_count,

        -- By frequency
        COUNT(DISTINCT CASE
            WHEN UPPER(COALESCE(s.sip_frequency,'')) = 'MONTHLY'
            THEN s.id END)                              AS active_sip_monthly,
        COUNT(DISTINCT CASE
            WHEN UPPER(COALESCE(s.sip_frequency,'')) = 'WEEKLY'
              OR UPPER(COALESCE(s.special_type,''))   = 'WEEKLY'
            THEN s.id END)                              AS active_sip_weekly,
        COUNT(DISTINCT CASE
            WHEN UPPER(COALESCE(s.sip_frequency,'')) = 'DAILY'
            THEN s.id END)                              AS active_sip_daily,

        -- Monthly commitment as of this date (monthly SIPs × their amount)
        SUM(CASE
            WHEN UPPER(COALESCE(s.sip_frequency,'')) = 'MONTHLY'
            THEN s.amount ELSE 0
        END)                                            AS monthly_sip_commit,

        SUM(CASE
            WHEN UPPER(COALESCE(s.sip_frequency,'')) = 'WEEKLY'
              OR UPPER(COALESCE(s.special_type,''))   = 'WEEKLY'
            THEN s.amount ELSE 0
        END)                                            AS weekly_sip_commit,

        SUM(CASE
            WHEN UPPER(COALESCE(s.sip_frequency,'')) = 'DAILY'
            THEN s.amount ELSE 0
        END)                                            AS daily_sip_commit

    FROM (SELECT DISTINCT user_id, order_date FROM txn_daily) t
    LEFT JOIN mf_transaction.mf_user_sip s
           ON s.user_id = t.user_id
          AND s.sip_start_date::DATE <= t.order_date
          AND (s.sip_end_date IS NULL OR s.sip_end_date::DATE >= t.order_date)
          AND s.status IN ('ACTIVE', 'PAUSED')
    GROUP BY 1, 2
)

-- ── Final Output ──────────────────────────────────────────────────────────────
SELECT
    -- ── SECTION 1: Keys (mirrors user_wise_orders_daily_v2) ──────────────────
    t.user_id,
    t.ucc,
    t.order_date,

    -- ── SECTION 2: Transaction Counts ────────────────────────────────────────
    t.total_mf_txn,         -- total MF transactions on this day
    t.sip_txn,              -- SIP instalment transactions
    t.lumpsum_txn,          -- lumpsum purchase transactions
    t.redemption_txn,       -- sell / redemption transactions
    t.switch_txn,           -- switch transactions
    t.successful_txn,       -- fully successful (payment + txn both success)
    t.failed_txn,           -- failed / rejected transactions

    -- ── SECTION 3: Rupee Amounts ─────────────────────────────────────────────
    ROUND(t.total_amount,       2)                      AS total_amount,
    ROUND(t.sip_amount,         2)                      AS sip_amount,
    ROUND(t.lumpsum_amount,     2)                      AS lumpsum_amount,
    ROUND(t.redemption_amount,  2)                      AS redemption_amount,

    -- ── SECTION 4: Active SIP Snapshot AS OF order_date ──────────────────────
    -- "How many SIPs did this user have registered and active on this date?"
    COALESCE(a.active_sip_count,   0)                  AS active_sip_count,
    COALESCE(a.active_sip_monthly, 0)                  AS active_sip_monthly,
    COALESCE(a.active_sip_weekly,  0)                  AS active_sip_weekly,
    COALESCE(a.active_sip_daily,   0)                  AS active_sip_daily,

    -- ── SECTION 5: SIP Commitment Load on this Date ──────────────────────────
    -- Useful to understand: what is user's total SIP exposure on a given day?
    ROUND(COALESCE(a.monthly_sip_commit, 0), 2)        AS monthly_sip_commit,
    ROUND(COALESCE(a.weekly_sip_commit,  0), 2)        AS weekly_sip_commit,
    ROUND(COALESCE(a.daily_sip_commit,   0), 2)        AS daily_sip_commit,

    -- Total monthly equivalent SIP commitment (DAILY × ~20 trading days, WEEKLY × 4)
    ROUND((
        COALESCE(a.monthly_sip_commit, 0)
      + COALESCE(a.weekly_sip_commit,  0) * 4
      + COALESCE(a.daily_sip_commit,   0) * 20
    ), 2)                                               AS monthly_equiv_sip_commit,

    -- ── Audit ─────────────────────────────────────────────────────────────────
    CURRENT_TIMESTAMP                                   AS _query_run_at

FROM txn_daily t
LEFT JOIN active_sip_as_of a
       ON t.user_id    = a.user_id
      AND t.order_date = a.order_date

ORDER BY t.user_id, t.order_date DESC
limit 1000
