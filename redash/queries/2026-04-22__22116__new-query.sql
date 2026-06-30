-- Redash query export
-- id: 22116
-- name: New Query
-- created_at: 2026-04-22T15:04:53.255Z
-- updated_at: 2026-04-22T15:04:53.255Z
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

-- ✅ ETF USERS
etf_users AS (
    SELECT DISTINCT 
        client_id::varchar AS user_id
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND traded_qty > 0
),

-- ✅ MARGIN USERS
margin_users AS (
    SELECT DISTINCT 
        client_id::varchar AS user_id
    FROM eq_fo_margin_pledge.pledge_request
    WHERE internal_status = 7
),

-- ✅ MF USERS
mf_users AS (
    SELECT DISTINCT
        pm_user_id::varchar AS user_id
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_status IN ('SUCCESS','UPLOADED','AMOUNTCREDITED')
      AND pm_transaction_id NOT LIKE 'E%'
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

ir_active as (
SELECT DISTINCT user_id
     FROM mf_paytmmoney.ir_users
     where status = 'ACTIVE'
     --WHERE financial_product = 'EQUITY'
      -- AND sub_product = 'CASH'
    
),

signups AS (
    SELECT DISTINCT user_id
    FROM mf_paytmmoney.user_profiles
)

SELECT 

    COUNT(DISTINCT s.user_id) AS signups,

    COUNT(DISTINCT e.user_id) AS esigns,

    COUNT(DISTINCT i.user_id) AS ir_ready,
    
    COUNT(DISTINCT ia.user_id) AS ir_active,

    COUNT(DISTINCT t.user_id) AS total_traded_users,

    -- 🔥 Core splits
    COUNT(DISTINCT CASE WHEN t.is_fno = 1 THEN t.user_id END) AS fno_traded_users,

    COUNT(DISTINCT CASE WHEN t.is_equity = 1 THEN t.user_id END) AS equity_traded_users,

    COUNT(DISTINCT CASE WHEN t.is_mtf = 1 THEN t.user_id END) AS mtf_traded_users,

    -- ✅ Additional product users
    COUNT(DISTINCT etf.user_id) AS etf_users,

    COUNT(DISTINCT mu.user_id) AS margin_users,

    COUNT(DISTINCT mf.user_id) AS mf_users

FROM signups s

LEFT JOIN esigns e 
    ON s.user_id = e.user_id

LEFT JOIN ir_ready i 
    ON s.user_id = i.user_id
    
LEFT JOIN ir_active ia 
    ON s.user_id = ia.user_id

LEFT JOIN traded_base t 
    ON s.user_id = t.user_id

LEFT JOIN etf_users etf
    ON s.user_id = etf.user_id

LEFT JOIN margin_users mu
    ON s.user_id = mu.user_id

LEFT JOIN mf_users mf
    ON s.user_id = mf.user_id;
