-- Redash query export
-- id: 22671
-- name: AG : ETF DTU MTU Counter
-- created_at: 2026-05-21T17:34:00.631Z
-- updated_at: 2026-05-21T17:34:24.953Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH live_etf_users AS (
    SELECT DISTINCT eq_client_id::varchar AS user_id
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_msg_code = 2222
      AND eq_exch_instrument_type = 'ETF'
      AND eq_cf_flag != '-1'
      AND eq_good_till_date::date = CURRENT_DATE
),
monthly_etf_users AS (
    SELECT DISTINCT client_id::varchar AS user_id
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND traded_qty > 0
      AND DATE_TRUNC('month', good_till_days_date::date) = DATE_TRUNC('month', CURRENT_DATE)
    UNION
    SELECT user_id FROM live_etf_users
)
SELECT
    (SELECT COUNT(*) FROM live_etf_users) AS live_etf_count,
    (SELECT COUNT(DISTINCT user_id) FROM monthly_etf_users) AS monthly_etf_count
