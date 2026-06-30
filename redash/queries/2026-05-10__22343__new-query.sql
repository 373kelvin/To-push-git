-- Redash query export
-- id: 22343
-- name: New Query
-- created_at: 2026-05-10T15:21:36.615Z
-- updated_at: 2026-05-10T16:18:25.068Z
-- tags: (none)
-- categories: retention, mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- MTF Monthly Retention Cohort
-- Added actual activity month column + M0/M1 bucket

WITH first_mtf_trade AS (
    SELECT
        client_id::varchar AS user_id,
        DATE_TRUNC('month', MIN(good_till_days_date::date))::date AS cohort_month
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND product = 'F'
    GROUP BY 1
),

monthly_activity AS (
    SELECT DISTINCT
        client_id::varchar AS user_id,
        DATE_TRUNC('month', good_till_days_date::date)::date AS activity_month
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND product = 'F'
),

cohort_base AS (
    SELECT
        f.user_id,
        f.cohort_month,
        m.activity_month,
        (
            (EXTRACT(YEAR FROM m.activity_month) - EXTRACT(YEAR FROM f.cohort_month)) * 12
            +
            (EXTRACT(MONTH FROM m.activity_month) - EXTRACT(MONTH FROM f.cohort_month))
        ) AS month_number
    FROM first_mtf_trade f
    JOIN monthly_activity m
        ON f.user_id = m.user_id
       AND m.activity_month >= f.cohort_month
),

cohort_size AS (
    SELECT
        cohort_month,
        COUNT(DISTINCT user_id) AS cohort_users
    FROM first_mtf_trade
    GROUP BY 1
),

retention AS (
    SELECT
        cohort_month,
        activity_month,
        month_number,
        'M' || month_number::varchar AS month_bucket,
        COUNT(DISTINCT user_id) AS retained_users
    FROM cohort_base
    GROUP BY 1,2,3,4
)

SELECT
    r.cohort_month,
    r.activity_month AS month_for_retention,
    c.cohort_users,
    r.month_number,
    r.month_bucket,
    r.retained_users,
    ROUND(100.0 * r.retained_users / c.cohort_users,2) AS retention_pct
FROM retention r
JOIN cohort_size c
    ON r.cohort_month = c.cohort_month
--WHERE r.cohort_month >= '2025-04-01'
ORDER BY 1 DESC, r.month_number;
