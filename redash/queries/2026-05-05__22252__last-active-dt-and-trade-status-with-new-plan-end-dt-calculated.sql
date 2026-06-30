-- Redash query export
-- id: 22252
-- name: last active dt and trade status with new plan end dt calculated
-- created_at: 2026-05-05T09:45:02.135Z
-- updated_at: 2026-05-05T09:49:01.707Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: start_date, end_date
WITH ucc AS (
    SELECT DISTINCT 
        user_id::VARCHAR    AS user_id,
        equity_ucc::VARCHAR AS equity_ucc
    FROM mf_paytmmoney.user_onboarding_details
),

plan AS (
    SELECT DISTINCT
        b.user_id::VARCHAR AS user_id,
        a.plan_id AS bkge_plan
    FROM dbo.client_brokerage_profile a
    JOIN ucc b
        ON a.party_code::VARCHAR = b.equity_ucc
    WHERE a.to_date LIKE '2049%'
),

subs AS (
    SELECT *
    FROM (
        SELECT
            customer_id::VARCHAR AS user_id,
            plan_end_date,
            ROW_NUMBER() OVER (
                PARTITION BY customer_id
                ORDER BY created_at DESC
            ) AS rn
        FROM subscription.customer_plan
        WHERE plan_status <> 'CANCELLED'
    ) x
    WHERE rn = 1
),

-- NEW: CLTV
cltv_data AS (
    SELECT
        user_id::varchar AS user_id,
        SUM(brokerage) AS cltv
    FROM analytics_team.user_wise_brokerage_daily
    GROUP BY user_id
),

-- NEW: CLTV 100 cross
cltv_100_cross AS (
    SELECT
        user_id,
        MIN(order_date)::date AS cltv_100_cross_date
    FROM (
        SELECT
            user_id::varchar AS user_id,
            order_date,
            SUM(brokerage) OVER (
                PARTITION BY user_id
                ORDER BY order_date
                ROWS UNBOUNDED PRECEDING
            ) AS running_cltv
        FROM analytics_team.user_wise_brokerage_daily
    ) x
    WHERE running_cltv >= 100
    GROUP BY user_id
),

-- NEW: IR
ir_data AS (
    SELECT
        user_id::varchar AS user_id,
        ir_ready::date AS ir_ready_date
    FROM analytics_team.user_wise_onboarding
)

SELECT DISTINCT 
    a.user_id::VARCHAR AS user_id,
    a.created_at,
    p.bkge_plan,
    s.plan_end_date::date AS plan_end_date,

    -- TRADE FLAG
    CASE 
        WHEN b.client_id IS NOT NULL THEN 'TRADED'
        ELSE 'NOT TRADED'
    END AS trade_status,

    -- NEW COLUMNS 👇
    i.ir_ready_date,
    COALESCE(c.cltv,0) AS cltv,

   CASE
    WHEN i.ir_ready_date IS NULL THEN NULL
    WHEN x.cltv_100_cross_date 
         BETWEEN i.ir_ready_date 
             AND i.ir_ready_date + 30
    THEN x.cltv_100_cross_date
    ELSE i.ir_ready_date + 30
END AS new_plan_end_dt,

CASE
    WHEN i.ir_ready_date IS NULL THEN 'NO_IR_READY'
    WHEN x.cltv_100_cross_date 
         BETWEEN i.ir_ready_date 
             AND i.ir_ready_date + 30
    THEN 'CLTV_HIT'
    ELSE '30D'
END AS plan_end_flag

FROM pf_analytics.user_activity_track a

LEFT JOIN eq_summary.order_summary b
    ON a.user_id::VARCHAR = b.client_id::VARCHAR
   AND b.good_till_days_date BETWEEN '{{start_date}}' AND '{{end_date}}'
   AND b.traded_qty > 0

LEFT JOIN plan p
    ON a.user_id::VARCHAR = p.user_id

LEFT JOIN subs s
    ON a.user_id::VARCHAR = s.user_id

LEFT JOIN cltv_data c
    ON a.user_id::VARCHAR = c.user_id

LEFT JOIN cltv_100_cross x
    ON a.user_id::VARCHAR = x.user_id

LEFT JOIN ir_data i
    ON a.user_id::VARCHAR = i.user_id

WHERE a.created_at BETWEEN '{{start_date}}' AND '{{end_date}}';
