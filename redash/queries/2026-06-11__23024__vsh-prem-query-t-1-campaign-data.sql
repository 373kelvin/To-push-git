-- Redash query export
-- id: 23024
-- name: VSH PREM query T-1 campaign data
-- created_at: 2026-06-11T15:29:14.672Z
-- updated_at: 2026-06-11T15:30:20.685Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH order_base AS (
    SELECT 
        client_id AS user_id,
        DATE(good_till_days_date) AS good_till_days_date,
        exch_order_no,
        segment,
        product,
        product_name,
        traded_qty
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND client_id IN {users_sql}
),

cohort_order_base AS (
    SELECT *
    FROM order_base
    WHERE DATE(good_till_days_date) < '{campaign_date}'
),

min_max AS (
    SELECT 
        user_id::varchar AS user_id,
        MIN(DATE(good_till_days_date)) AS ftd,
        MAX(DATE(good_till_days_date)) AS ltd
    FROM cohort_order_base
    GROUP BY 1
),

t_minus_1 AS (
    SELECT 
        user_id::varchar AS user_id,
        1 AS trader,
        DATE(good_till_days_date) AS trade_date,

        MAX(CASE WHEN segment = 'D' THEN 1 ELSE 0 END) AS fno_order,
        MAX(CASE WHEN segment = 'E' THEN 1 ELSE 0 END) AS equity_order,
        MAX(CASE WHEN product = 'F' THEN 1 ELSE 0 END) AS mtf_order,

        COUNT(exch_order_no) AS orders

    FROM order_base
    WHERE DATE(good_till_days_date) = '{campaign_date}'
    GROUP BY 1,2,3
),

brokerage AS (
    SELECT 
        user_id::varchar AS user_id,
        order_date::date AS order_date,
        SUM(total_brokerage) AS brokerage
    FROM analytics_team.user_wise_brokerage_daily_v2
    GROUP BY 1,2
),

cltv AS (
    SELECT 
        user_id,
        SUM(brokerage) AS cltv
    FROM brokerage
    GROUP BY 1
),

before_campaign AS (

    SELECT DISTINCT
        a.user_id,
        b.ftd,
        b.ltd,
        d.cltv,

        MAX(CASE WHEN a.segment = 'D' THEN 1 ELSE 0 END) AS fno_order,
        MAX(CASE WHEN a.segment = 'E' THEN 1 ELSE 0 END) AS equity_order,
        MAX(CASE WHEN a.product = 'F' THEN 1 ELSE 0 END) AS mtf_order,

        CASE 
            WHEN MAX(CASE WHEN a.segment = 'D' THEN 1 ELSE 0 END) > 0 
                 AND d.cltv >= 100 
            THEN 'FNO_GT100'

            WHEN MAX(CASE WHEN a.segment = 'D' THEN 1 ELSE 0 END) <= 0
                 AND MAX(CASE WHEN a.product = 'F' THEN 1 ELSE 0 END) > 0
                 AND d.cltv >= 100 
            THEN 'MTF_GT100'

            WHEN MAX(CASE WHEN a.segment = 'D' THEN 1 ELSE 0 END) <= 0
                 AND MAX(CASE WHEN a.product = 'F' THEN 1 ELSE 0 END) <= 0
                 AND MAX(CASE WHEN a.segment = 'E' THEN 1 ELSE 0 END) > 0
                 AND d.cltv >= 100 
            THEN 'EQ_GT100'

            WHEN MAX(CASE WHEN a.segment = 'D' THEN 1 ELSE 0 END) > 0 
                 AND d.cltv < 100 
            THEN 'FNO_LT100'

            WHEN MAX(CASE WHEN a.segment = 'D' THEN 1 ELSE 0 END) <= 0
                 AND MAX(CASE WHEN a.product = 'F' THEN 1 ELSE 0 END) > 0
                 AND d.cltv < 100 
            THEN 'MTF_LT100'

            WHEN MAX(CASE WHEN a.segment = 'D' THEN 1 ELSE 0 END) <= 0
                 AND MAX(CASE WHEN a.product = 'F' THEN 1 ELSE 0 END) <= 0
                 AND MAX(CASE WHEN a.segment = 'E' THEN 1 ELSE 0 END) > 0
                 AND d.cltv < 100 
            THEN 'EQ_LT100'
        END AS cohort,

        TO_CHAR(b.ftd, 'yyyy-mm') AS ftm,

        CASE 
            WHEN b.ftd IS NULL THEN NULL
            ELSE 'M' || DATEDIFF(month, b.ftd, CURRENT_DATE)
        END AS tenure,

        CASE 
            WHEN b.ftd IS NULL THEN NULL

            WHEN DATEDIFF(month, b.ftd, CURRENT_DATE) = 0 THEN 'M0'
            WHEN DATEDIFF(month, b.ftd, CURRENT_DATE) = 1 THEN 'M1'
            WHEN DATEDIFF(month, b.ftd, CURRENT_DATE) = 2 THEN 'M2'
            WHEN DATEDIFF(month, b.ftd, CURRENT_DATE) = 3 THEN 'M3'

            WHEN DATEDIFF(month, b.ftd, CURRENT_DATE) BETWEEN 4 AND 6 THEN 'M4-M6'
            WHEN DATEDIFF(month, b.ftd, CURRENT_DATE) BETWEEN 7 AND 12 THEN 'M7-M12'
            WHEN DATEDIFF(month, b.ftd, CURRENT_DATE) BETWEEN 13 AND 24 THEN 'M13-M24'

            ELSE 'M24+'
        END AS bucketization,

        CURRENT_DATE::date - b.ltd::date AS ltd_days,

        CASE 
            WHEN CURRENT_DATE::date - b.ltd::date <= 7 THEN '<=7 days'
            WHEN CURRENT_DATE::date - b.ltd::date BETWEEN 8 AND 15 THEN '7-15 days'
            WHEN CURRENT_DATE::date - b.ltd::date BETWEEN 16 AND 30 THEN '16-30 days'
            WHEN CURRENT_DATE::date - b.ltd::date BETWEEN 31 AND 60 THEN '30-60 days'
            WHEN CURRENT_DATE::date - b.ltd::date BETWEEN 61 AND 180 THEN '60-180 days'
            WHEN CURRENT_DATE::date - b.ltd::date BETWEEN 181 AND 360 THEN '180-360 days'
            WHEN CURRENT_DATE::date - b.ltd::date BETWEEN 361 AND 730 THEN '360-720 days'
            ELSE '>720 days'
        END AS ltd_bucket,

        CASE 
            WHEN TO_CHAR(b.ltd,'yyyy-mm') = TO_CHAR(CURRENT_DATE,'yyyy-mm')
            THEN 'MTU'
            ELSE 'NON-MTU'
        END AS mtu_nonmtu,

        CASE 
            WHEN CURRENT_DATE::date - b.ltd::date > 730
            THEN 'dormant'
        END AS dormant

    FROM cohort_order_base a

    JOIN min_max b
        ON a.user_id = b.user_id

    LEFT JOIN cltv d
        ON a.user_id = d.user_id

    GROUP BY
        a.user_id,
        b.ftd,
        b.ltd,
        d.cltv
),

on_campaign AS (

    SELECT 
        a.user_id,
        a.trade_date,
        a.trader,
        c.brokerage,
        a.fno_order,
        a.equity_order,
        a.mtf_order,
        a.orders

    FROM t_minus_1 a

    LEFT JOIN brokerage c
        ON a.user_id = c.user_id
       AND a.trade_date = c.order_date
)

SELECT
    Distinct a.user_id,
    case when c.user_id is not null then 1 else 0 end as traded,
    c.brokerage,
    c.orders,
    c.fno_order,
    c.equity_order,
    c.mtf_order,
    b.cohort,
    b.tenure,
    b.bucketization,
    b.ltd,
    b.ltd_days,
    b.ltd_bucket,
    b.mtu_nonmtu
FROM order_base as a
LEFT JOIN before_campaign b ON a.user_id = b.user_id
LEFT JOIN on_campaign c ON a.user_id = c.user_id;
