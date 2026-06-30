-- Redash query export
-- id: 22328
-- name: today DTU in MTF
-- created_at: 2026-05-08T17:19:41.775Z
-- updated_at: 2026-05-08T20:01:30.813Z
-- tags: (none)
-- categories: mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
/* Today DTU in MTF product (product id = F) */

SELECT COUNT(DISTINCT client_id)
FROM
(
    SELECT eq_client_id AS client_id
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_cf_flag != '-1'
      AND eq_msg_code = '2222'
      AND eq_good_till_date::date = CURRENT_DATE
      AND eq_product_id = 'F'
    GROUP BY 1

    UNION ALL

    SELECT drv_client_id AS client_id
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty > 0
      AND drv_cf_flag != '-1'
      AND drv_msg_code = '2222'
      AND drv_good_till_date::date = CURRENT_DATE
      AND drv_product_id = 'F'
    GROUP BY 1
) a
WHERE client_id::varchar IN
(
    SELECT user_id::varchar
    FROM mf_paytmmoney.ir_users
    WHERE sub_product = 'MTF'
      AND status = 'ACTIVE'
      AND readiness_date IS NOT NULL
);
