-- Redash query export
-- id: 22200
-- name: Funds Avail Non MTU
-- created_at: 2026-04-29T06:51:27.846Z
-- updated_at: 2026-04-29T07:12:42.783Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH latest_funds AS (
    SELECT 
        b.user_id,
        a.vdt_running_bal AS funds
    FROM (
        SELECT ucc, vdt_running_bal
        FROM (
            SELECT 
                ucc, 
                vdt_running_bal,
                ROW_NUMBER() OVER (
                    PARTITION BY ucc 
                    ORDER BY vdt DESC, sno DESC
                ) AS rn
            FROM dbo.ledger_staging_new
        ) t
        WHERE rn = 1
    ) a
    LEFT JOIN mf_paytmmoney.user_onboarding_details b 
        ON a.ucc = b.equity_ucc
),

traded_users AS (
SELECT DISTINCT user_id
FROM analytics_team.user_wise_orders_daily_v2
WHERE DATE_TRUNC('month', order_date) = DATE_TRUNC('month', CURRENT_DATE)
AND total_orders > 0   -- or traded_qty > 0
)

SELECT 
f.user_id,
f.funds
FROM latest_funds f
LEFT JOIN traded_users t
ON f.user_id = t.user_id
WHERE t.user_id IS NULL
AND f.funds > 0
