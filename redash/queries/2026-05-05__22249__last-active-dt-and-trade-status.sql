-- Redash query export
-- id: 22249
-- name: last active dt and trade status
-- created_at: 2026-05-05T04:50:58.752Z
-- updated_at: 2026-05-05T06:52:07.896Z
-- tags: (none)
-- categories: eq_trading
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
)

SELECT DISTINCT 
    a.user_id::VARCHAR AS user_id,
    a.created_at,
    p.bkge_plan,
    s.plan_end_date::date AS plan_end_date,
    CASE 
        WHEN b.client_id IS NOT NULL THEN 'TRADED'
        ELSE 'NOT TRADED'
    END AS trade_status

FROM pf_analytics.user_activity_track a

LEFT JOIN eq_summary.order_summary b
    ON a.user_id::VARCHAR = b.client_id::VARCHAR
   AND b.good_till_days_date BETWEEN '{{start_date}}' AND '{{end_date}}' -- filter on trade date
   AND b.traded_qty > 0

LEFT JOIN plan p
    ON a.user_id::VARCHAR = p.user_id

LEFT JOIN subs s
    ON a.user_id::VARCHAR = s.user_id

WHERE a.created_at BETWEEN '{{start_date}}' AND '{{end_date}}'  -- filter on activity date
