-- Redash query export
-- id: 22640
-- name: "ETF AUM Holders — App Visitors (Last 1M) with No Trades in 2M"
-- created_at: 2026-05-21T06:02:14.930Z
-- updated_at: 2026-05-21T06:04:17.642Z
-- tags: (none)
-- categories: mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH etf_aum AS (
    SELECT 
        user_id::varchar AS user_id,
        SUM(COALESCE(holding_quantity, 0) * COALESCE(close_price, 0)) AS etf_aum
    FROM analytics_team.rms_client_security_limit_master
    WHERE isin LIKE 'INF%'
      AND holding_quantity > 0
    GROUP BY 1
),

last_trade AS (
    SELECT 
        user_id::varchar AS user_id,
        MAX(order_date)::date AS last_trade_date
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE total_orders > 0
    GROUP BY 1
)

SELECT
    u.user_id::varchar,
    u.last_visited_date,
    lt.last_trade_date,
    ea.etf_aum

FROM analytics_team.ever_traded_users_behavoiour4 u

LEFT JOIN etf_aum ea
    ON u.user_id::varchar = ea.user_id

LEFT JOIN last_trade lt
    ON u.user_id::varchar = lt.user_id

WHERE
    -- Has ETF AUM
    ea.etf_aum > 0

    -- Visited app in the last 1 month
    AND u.last_visited_date >= DATEADD('month', -1, CURRENT_DATE)

    -- Not traded in the last 2 months
    AND (
        lt.last_trade_date IS NULL
        OR lt.last_trade_date < DATEADD('month', -2, CURRENT_DATE)
    )
