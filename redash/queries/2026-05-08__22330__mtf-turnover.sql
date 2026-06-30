-- Redash query export
-- id: 22330
-- name: MTF Turnover
-- created_at: 2026-05-08T17:19:58.383Z
-- updated_at: 2026-05-08T22:05:10.059Z
-- tags: (none)
-- categories: mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
/* Today MTF Turnover (Normal)
   turnover = traded_qty * avg_price
   only traded_qty > 0
   product = F
*/

SELECT 
    isNull(SUM(turnover),0) AS mtf_turnover
FROM
(
    SELECT 
        (eq_total_traded_qty::numeric * eq_avg_price::numeric) AS turnover
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_cf_flag <> '-1'
      AND eq_msg_code = '2222'
      AND eq_good_till_date::date = CURRENT_DATE
      AND eq_product_id = 'F'

    UNION ALL

    SELECT 
        (drv_total_traded_qty::numeric * drv_avg_price::numeric) AS turnover
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty > 0
      AND drv_cf_flag <> '-1'
      AND drv_msg_code = '2222'
      AND drv_good_till_date::date = CURRENT_DATE
      AND drv_product_id = 'F'
) a;
