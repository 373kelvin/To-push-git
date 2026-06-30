-- Redash query export
-- id: 22342
-- name: DOD MTF Activity
-- created_at: 2026-05-10T01:38:16.709Z
-- updated_at: 2026-05-11T11:16:55.912Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- Current Month MTF Daily Metrics
-- Historical + Today Live Data (Fixed datatype mismatch)

SELECT
    trade_date,
    COUNT(DISTINCT client_id) AS active_users,
    COUNT(DISTINCT exch_order_no) AS total_orders,
    ROUND(SUM(turnover),2) AS total_turnover,
    ROUND(SUM(turnover) / NULLIF(COUNT(DISTINCT client_id),0),2) AS avg_turnover_per_user
FROM (

    -- Historical table (till yesterday)
    SELECT
        DATE(good_till_days_date) AS trade_date,
        client_id::varchar AS client_id,
        exch_order_no::varchar AS exch_order_no,
        (avg_traded_price * traded_qty) AS turnover
    FROM eq_summary.order_summary
    WHERE segment = 'E'
      AND traded_qty > 0
      AND product = 'F'
      AND DATE_TRUNC('month', good_till_days_date::date) = DATE_TRUNC('month', CURRENT_DATE)
      AND good_till_days_date::date < CURRENT_DATE

    UNION ALL

    -- Live table (today)
    SELECT
        eq_good_till_date::date AS trade_date,
        eq_client_id::varchar AS client_id,
        eq_exch_order_no::varchar AS exch_order_no,
        (eq_avg_price * eq_total_traded_qty) AS turnover
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_product_id = 'F'
      AND eq_cf_flag != '-1'
      AND eq_msg_code = '2222'
      AND eq_good_till_date::date = CURRENT_DATE

) a
GROUP BY 1
ORDER BY 1 desc ;
