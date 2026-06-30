-- Redash query export
-- id: 22672
-- name: AG : ETF Today Turnover Counter
-- created_at: 2026-05-21T17:34:22.794Z
-- updated_at: 2026-05-22T11:42:28.094Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    CASE 
        WHEN SUM(turnover) >= 10000000 
            THEN ROUND(SUM(turnover)/10000000.0, 2)::varchar || ' Cr'
        WHEN SUM(turnover) >= 100000 
            THEN ROUND(SUM(turnover)/100000.0, 2)::varchar || ' L'
        ELSE ROUND(SUM(turnover),0)::varchar
    END AS etf_turnover
FROM (
    SELECT (eq_total_traded_qty::numeric * eq_avg_price::numeric) AS turnover
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_cf_flag <> '-1'
      AND eq_msg_code = '2222'
      AND eq_good_till_date::date = CURRENT_DATE
      AND eq_exch_instrument_type = 'ETF'
) a;
