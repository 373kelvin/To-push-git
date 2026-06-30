-- Redash query export
-- id: 22115
-- name: New Query
-- created_at: 2026-04-22T14:29:10.084Z
-- updated_at: 2026-04-22T14:29:10.084Z
-- tags: (none)
-- categories: onboarding, mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH traded_base AS (
    SELECT 
        client_id::varchar AS user_id,

        MAX(CASE WHEN segment = 'D' THEN 1 END) AS is_fno,
        
        MAX(CASE 
            WHEN segment = 'E' 
             AND (product_name IS NULL OR product_name <> 'MTF') 
            THEN 1 
        END) AS is_equity,
        
        MAX(CASE 
            WHEN product_name = 'MTF' 
            THEN 1 
        END) AS is_mtf

    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    GROUP BY 1
),

esigns AS (
    SELECT DISTINCT user_id
    FROM mf_paytmmoney.user_onboarding_journey
    WHERE onboarding_step = 'E_SIGN'
      AND sub_product = 'CASH'
      AND status = 'VERIFIED'
),

ir_ready AS (
    SELECT DISTINCT user_id
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'CASH'
      AND readiness_date IS NOT NULL
),

signups AS (
    SELECT DISTINCT user_id
    FROM mf_paytmmoney.user_profiles
)

SELECT 

    COUNT(DISTINCT s.user_id) AS signups,

    COUNT(DISTINCT e.user_id) AS esigns,

    COUNT(DISTINCT i.user_id) AS ir_ready,

    COUNT(DISTINCT t.user_id) AS total_traded_users,

    -- 🔥 splits
    COUNT(DISTINCT CASE WHEN t.is_fno = 1 THEN t.user_id END) AS fno_traded_users,

    COUNT(DISTINCT CASE WHEN t.is_equity = 1 THEN t.user_id END) AS equity_traded_users,

    COUNT(DISTINCT CASE WHEN t.is_mtf = 1 THEN t.user_id END) AS mtf_traded_users

FROM signups s
LEFT JOIN esigns e ON s.user_id = e.user_id
LEFT JOIN ir_ready i ON s.user_id = i.user_id
LEFT JOIN traded_base t ON s.user_id = t.user_id;
