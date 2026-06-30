-- Redash query export
-- id: 22329
-- name: New Query
-- created_at: 2026-05-08T17:19:41.775Z
-- updated_at: 2026-05-08T17:19:41.775Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
/* Today NEW MTF Users Turnover */

SELECT 
    SUM(turnover) AS mtf_turnover
FROM
(
    SELECT 
        eq_client_id AS client_id,
        (eq_total_traded_qty::numeric * eq_avg_price::numeric) AS turnover
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_cf_flag <> '-1'
      AND eq_msg_code = '2222'
      AND eq_good_till_date::date = CURRENT_DATE
      AND eq_product_id = 'F'

    UNION ALL

    SELECT 
        drv_client_id AS client_id,
        (drv_total_traded_qty::numeric * drv_avg_price::numeric) AS turnover
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty > 0
      AND drv_cf_flag <> '-1'
      AND drv_msg_code = '2222'
      AND drv_good_till_date::date = CURRENT_DATE
      AND drv_product_id = 'F'
) a

WHERE a.client_id::varchar IN
(
    SELECT user_id::varchar
    FROM mf_paytmmoney.ir_users
    WHERE sub_product = 'MTF'
      AND status = 'ACTIVE'
      AND readiness_date IS NOT NULL
)

AND a.client_id::varchar NOT IN
(
    SELECT DISTINCT client_id::varchar
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND product = 'F'
);
