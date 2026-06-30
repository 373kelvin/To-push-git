-- Redash query export
-- id: 22685
-- name: AG : ETF Current Month Retention M0-M24+
-- created_at: 2026-05-21T17:59:36.920Z
-- updated_at: 2026-05-21T18:09:22.258Z
-- tags: (none)
-- categories: retention, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH first_etf_trade_historical AS (
    SELECT 
        client_id::varchar AS user_id,
        MIN(good_till_days_date::date) AS first_trade_date
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND exch_instrument_type = 'ETF'
      AND good_till_days_date::date < CURRENT_DATE
    GROUP BY 1
),

live_etf_users AS (
    SELECT DISTINCT 
        eq_client_id::varchar AS user_id
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_msg_code = 2222
      AND eq_exch_instrument_type = 'ETF'
      AND eq_cf_flag != '-1'
      AND eq_good_till_date::date = CURRENT_DATE
),

first_etf_trade AS (
    SELECT 
        user_id,
        DATE_TRUNC('month', MIN(first_trade_date))::date AS cohort_month
    FROM (
        SELECT 
            user_id, 
            first_trade_date 
        FROM first_etf_trade_historical

        UNION ALL

        SELECT 
            l.user_id, 
            CURRENT_DATE AS first_trade_date
        FROM live_etf_users l
        LEFT JOIN first_etf_trade_historical h 
            ON l.user_id = h.user_id
        WHERE h.user_id IS NULL
    ) combined
    GROUP BY 1
),

closed_month_users AS (
    SELECT DISTINCT 
        client_id::varchar AS user_id
    FROM eq_summary.order_summary
    WHERE DATE_TRUNC('month', good_till_days_date) = DATE_TRUNC('month', CURRENT_DATE)
      AND good_till_days_date::date < CURRENT_DATE
      AND traded_qty > 0
      AND exch_instrument_type = 'ETF'
),

current_month_activity AS (
    SELECT DISTINCT 
        user_id,
        DATE_TRUNC('month', CURRENT_DATE)::date AS activity_month
    FROM (
        SELECT user_id FROM live_etf_users

        UNION

        SELECT user_id FROM closed_month_users
    ) a
),

cohort_base AS (
    SELECT 
        f.user_id,
        f.cohort_month,
        c.activity_month,

        (
            (EXTRACT(YEAR FROM c.activity_month) - EXTRACT(YEAR FROM f.cohort_month)) * 12
            + 
            (EXTRACT(MONTH FROM c.activity_month) - EXTRACT(MONTH FROM f.cohort_month))
        ) AS raw_month_number

    FROM first_etf_trade f
    JOIN current_month_activity c 
        ON f.user_id = c.user_id
),

cohort_size AS (
    SELECT 
        cohort_month,
        COUNT(DISTINCT user_id) AS cohort_users
    FROM first_etf_trade
    GROUP BY 1
),

retention AS (
    SELECT 
        cohort_month,
        activity_month,

        CASE 
            WHEN raw_month_number >= 24 THEN 24
            ELSE raw_month_number
        END AS month_number,

        CASE 
            WHEN raw_month_number >= 24 THEN 'M24+'
            ELSE 'M' || raw_month_number::varchar
        END AS month_bucket,

        COUNT(DISTINCT user_id) AS retained_users

    FROM cohort_base
    GROUP BY 1,2,3,4
)

SELECT 
    r.cohort_month,
    r.activity_month AS current_month,
    c.cohort_users,
    r.month_number,
    r.month_bucket,
    r.retained_users,

    ROUND(
        100.0 * r.retained_users / NULLIF(c.cohort_users, 0),
        2
    ) AS retention_pct,

    CURRENT_DATE AS data_as_of

FROM retention r
JOIN cohort_size c 
    ON r.cohort_month = c.cohort_month

ORDER BY 
    r.cohort_month DESC,
    r.month_number;
