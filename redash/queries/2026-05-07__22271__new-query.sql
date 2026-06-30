-- Redash query export
-- id: 22271
-- name: New Query
-- created_at: 2026-05-07T05:42:48.006Z
-- updated_at: 2026-05-07T05:42:48.006Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH product_flag AS (

    SELECT
        client_id AS user_id,

        CASE
            WHEN segment = 'D' THEN 'FNO'
            WHEN product_name = 'MTF' THEN 'MTF'
            WHEN segment = 'E'
                 AND (product <> 'F' OR product_name <> 'MTF')
            THEN 'Equity'
        END AS latest_product_flag,

        good_till_days_date,

        ROW_NUMBER() OVER (
            PARTITION BY client_id
            ORDER BY good_till_days_date DESC
        ) AS rn

    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND good_till_days_date IS NOT NULL
),

latest_product AS (

    SELECT
        user_id,
        latest_product_flag
    FROM product_flag
    WHERE rn = 1
),

base AS (

    SELECT
        a.user_id,

        CASE 
            WHEN CURRENT_DATE::date - a.last_trade_date::date <= 7 THEN '<=7 days'
            WHEN CURRENT_DATE::date - a.last_trade_date::date BETWEEN 8 AND 15 THEN '7-15 days'
            WHEN CURRENT_DATE::date - a.last_trade_date::date BETWEEN 16 AND 30 THEN '16-30 days'
            WHEN CURRENT_DATE::date - a.last_trade_date::date BETWEEN 31 AND 60 THEN '30-60 days'
            WHEN CURRENT_DATE::date - a.last_trade_date::date BETWEEN 61 AND 180 THEN '60-180 days'
            WHEN CURRENT_DATE::date - a.last_trade_date::date BETWEEN 181 AND 360 THEN '180-360 days'
            WHEN CURRENT_DATE::date - a.last_trade_date::date BETWEEN 361 AND 730 THEN '360-720 days'
            ELSE '>720 days'
        END AS ltd_bucket,

        lp.latest_product_flag

    FROM analytics_team.ever_traded_users_behavoiour4 a

    LEFT JOIN latest_product lp
        ON a.user_id = lp.user_id
)

SELECT
    ltd_bucket,

    COUNT(DISTINCT user_id) AS distinct_users,

    COUNT(DISTINCT CASE
        WHEN latest_product_flag = 'FNO'
        THEN user_id
    END) AS fno_users,

    COUNT(DISTINCT CASE
        WHEN latest_product_flag = 'Equity'
        THEN user_id
    END) AS eq_users,

    COUNT(DISTINCT CASE
        WHEN latest_product_flag = 'MTF'
        THEN user_id
    END) AS mtf_users

FROM base

GROUP BY 1

ORDER BY 1;
