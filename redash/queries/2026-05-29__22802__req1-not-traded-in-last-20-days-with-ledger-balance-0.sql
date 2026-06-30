-- Redash query export
-- id: 22802
-- name: REQ1  Not Traded in Last 20 Days with Ledger Balance > 0
-- created_at: 2026-05-29T07:25:27.358Z
-- updated_at: 2026-05-29T12:55:42.144Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH base_users AS (
    
    SELECT DISTINCT 
        a.user_id::VARCHAR AS user_id,
        a.status AS account_status 
    FROM mf_paytmmoney.ir_users a
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'CASH'
),

last_trade AS (
    SELECT 
        user_id::VARCHAR AS user_id,
        MAX(order_date)::DATE AS last_trade_date
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE total_orders > 0
    GROUP BY 1
),

ucc AS (
    SELECT DISTINCT
        user_id::VARCHAR AS user_id,
        equity_ucc::VARCHAR AS equity_ucc
    FROM mf_paytmmoney.user_onboarding_details
),

ledger AS (
    SELECT
        n.user_id AS user_id,
        m.vdt_running_bal::BIGINT AS ledger_balance
    FROM (
        SELECT
            ucc,
            vdt_running_bal,
            ROW_NUMBER() OVER (
                PARTITION BY ucc
                ORDER BY voucher_date DESC, sno DESC
            ) AS rnk
        FROM dbo.ledger_staging_new
    ) m
    JOIN ucc n
        ON m.ucc::VARCHAR = n.equity_ucc
    WHERE m.rnk = 1
)

SELECT
    u.user_id,
    c.equity_ucc AS ucc,
    lt.last_trade_date,
    l.ledger_balance,
    u.account_status
FROM base_users u
LEFT JOIN last_trade lt
    ON u.user_id = lt.user_id
LEFT JOIN ledger l
    ON u.user_id = l.user_id
LEFT JOIN ucc c
    ON u.user_id = c.user_id
WHERE
    COALESCE(l.ledger_balance,0) > 0
    AND (
        lt.last_trade_date IS NULL
        OR lt.last_trade_date < CURRENT_DATE - 20
    )
ORDER BY l.ledger_balance DESC;
