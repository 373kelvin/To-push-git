-- Redash query export
-- id: 22517
-- name: SIP Pulse Matrix (AUTO ) new , retain , activate
-- created_at: 2026-05-15T16:42:48.374Z
-- updated_at: 2026-05-17T17:40:24.072Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH 

first_mf_cte AS (
    SELECT cast(pm_user_id as varchar) as user_id,
           MIN(transaction_date::date) AS first_sip_date
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
      AND pm_payment_status = 'PAYMENTDONE'
      AND pm_investment_type = 'SIP'
      AND transaction_date IS NOT NULL
    GROUP BY 1
),


etf_sip_first_cte AS (
    SELECT cast(client_id as varchar) as user_id,
           min(date(good_till_days_date)) as etf_sip_first_dt
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND platform_name = 'system-sip'
      AND traded_qty > 0
    GROUP BY 1
),



eq_sip_monthly_activity AS (
    SELECT cast(pm_user_id as varchar) as user_id,
           -- T Month (Current Month)
           MAX(CASE WHEN date_trunc('month', transaction_date::date) = date_trunc('month', CURRENT_DATE) THEN 1 ELSE 0 END) as has_t_month,
           -- T-1 Month (Last Month)
           MAX(CASE WHEN date_trunc('month', transaction_date::date) = date_trunc('month', CURRENT_DATE - INTERVAL '1 month') THEN 1 ELSE 0 END) as has_t_minus_1,
           -- Before T-1 Month (Anything strictly before last month)
           MAX(CASE WHEN date_trunc('month', transaction_date::date) < date_trunc('month', CURRENT_DATE - INTERVAL '1 month') THEN 1 ELSE 0 END) as has_before_t_minus_1
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
      AND pm_payment_status = 'PAYMENTDONE'
      AND pm_investment_type = 'SIP'
    GROUP BY 1
),


etf_sip_monthly_activity AS (
    SELECT cast(client_id as varchar) as user_id,
           MAX(CASE WHEN date_trunc('month', date(good_till_days_date)) = date_trunc('month', CURRENT_DATE) THEN 1 ELSE 0 END) as has_t_month,
           MAX(CASE WHEN date_trunc('month', date(good_till_days_date)) = date_trunc('month', CURRENT_DATE - INTERVAL '1 month') THEN 1 ELSE 0 END) as has_t_minus_1,
           MAX(CASE WHEN date_trunc('month', date(good_till_days_date)) < date_trunc('month', CURRENT_DATE - INTERVAL '1 month') THEN 1 ELSE 0 END) as has_before_t_minus_1
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND platform_name = 'system-sip'
      AND traded_qty > 0
    GROUP BY 1
)


SELECT 
    -- EQ SIP COLUMNS
    COUNT(DISTINCT CASE WHEN eq.has_t_month = 1 AND date_trunc('month', f_eq.first_sip_date) = date_trunc('month', CURRENT_DATE) THEN eq.user_id END) AS eq_new,
    COUNT(DISTINCT CASE WHEN eq.has_t_month = 1 AND eq.has_t_minus_1 = 1 THEN eq.user_id END) AS eq_retain,
    COUNT(DISTINCT CASE WHEN eq.has_t_month = 1 AND eq.has_before_t_minus_1 = 1 AND eq.has_t_minus_1 = 0 THEN eq.user_id END) AS eq_activation,

    -- ETF SIP COLUMNS
    COUNT(DISTINCT CASE WHEN etf.has_t_month = 1 AND date_trunc('month', f_etf.etf_sip_first_dt) = date_trunc('month', CURRENT_DATE) THEN etf.user_id END) AS etf_new,
    COUNT(DISTINCT CASE WHEN etf.has_t_month = 1 AND etf.has_t_minus_1 = 1 THEN etf.user_id END) AS etf_retain,
    COUNT(DISTINCT CASE WHEN etf.has_t_month = 1 AND etf.has_before_t_minus_1 = 1 AND etf.has_t_minus_1 = 0 THEN etf.user_id END) AS etf_activation

FROM eq_sip_monthly_activity eq
FULL OUTER JOIN etf_sip_monthly_activity etf ON eq.user_id = etf.user_id
LEFT JOIN first_mf_cte f_eq ON eq.user_id = f_eq.user_id
LEFT JOIN etf_sip_first_cte f_etf ON etf.user_id = f_etf.user_id;
