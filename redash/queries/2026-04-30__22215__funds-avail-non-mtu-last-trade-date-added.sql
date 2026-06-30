-- Redash query export
-- id: 22215
-- name: Funds Avail Non MTU, Last trade date added
-- created_at: 2026-04-30T06:56:54.768Z
-- updated_at: 2026-04-30T06:56:54.768Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH latest_funds AS (
    SELECT 
        b.user_id::varchar,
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
    SELECT DISTINCT user_id::varchar
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE DATE_TRUNC('month', order_date) = DATE_TRUNC('month', CURRENT_DATE)
      AND total_orders > 0
),
last_trade AS (
    SELECT 
        user_id::varchar,
        MAX(order_date) AS last_trade_date
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE total_orders > 0   -- or traded_qty > 0
    GROUP BY user_id
)
SELECT 
    f.user_id,
    f.funds,
    lt.last_trade_date
FROM latest_funds f
LEFT JOIN traded_users t
    ON f.user_id::varchar = t.user_id::varchar
LEFT JOIN last_trade lt
    ON f.user_id::varchar = lt.user_id::varchar
WHERE t.user_id IS NULL
  AND f.funds > 0
