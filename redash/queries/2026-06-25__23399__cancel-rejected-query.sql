-- Redash query export
-- id: 23399
-- name: CANCEL REJECTED QUERY
-- created_at: 2026-06-25T12:07:09.824Z
-- updated_at: 2026-06-25T12:38:27.226Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: start_date, end_date
WITH base AS (
    SELECT 
        user_id::varchar AS pml_user_id,
        MIN(readiness_date::date) AS readiness_date
    FROM mf_paytmmoney.ir_users
   WHERE financial_product = 'EQUITY'
AND sub_product = 'CASH'
AND (
    readiness_date IS NULL
    OR readiness_date::date BETWEEN '{{ start_date }}'::date AND '{{ end_date }}'::date
)
    
    GROUP BY 1
),

failed_orders_raw AS (
    -- Historical: order_summary
    SELECT
        client_id::varchar        AS client_id,
        order_no::varchar         AS order_no,
        status::varchar           AS source_status,
        traded_qty,
        good_till_days_date::date AS order_date,
        symbol::varchar           AS symbol,
        'order_summary'           AS source_table
    FROM eq_summary.order_summary
    WHERE traded_qty < 1

    UNION ALL

    -- Live EQ
    SELECT
        eq_client_id::varchar,
        eq_order_no::varchar,
        eq_ord_status::varchar,
        eq_total_traded_qty,
        eq_good_till_date::date,
        eq_custom_symbol::varchar,
        'eq_orders'
    FROM eq_mo_oms.eq_orders
   WHERE eq_total_traded_qty = 0
  AND eq_cf_flag != '-1'
  AND eq_ord_status IN ('C', 'R')   -- add this
    --  AND eq_msg_code = '2222'

    UNION ALL

    -- Live DRV
    SELECT
        drv_client_id::varchar,
        drv_order_no::varchar,
        drv_status::varchar,
        drv_total_traded_qty,
        drv_good_till_date::date,
        drv_custom_symbol::varchar,
        'drv_orders'
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty = 0
  AND drv_cf_flag != '-1'
  AND drv_status IN ('C', 'R')
      --AND drv_msg_code = '2222'

    UNION ALL

    -- Hold orders (pre-IR, may never reach OMS)
    SELECT
        client_id::varchar,
        hold_order_no::varchar,
        status::varchar,
        NULL,
        created_time::date,
        isin::varchar,           -- ISIN as symbol fallback
        'hold_orders'
    FROM eq_fo_charter.hold_orders
    WHERE status IN ('Cancelled', 'Rejected', 'Pump Failed')
),

failed_orders AS (
    SELECT DISTINCT
        fo.client_id,
        fo.order_no,
        COALESCE(ho.status, fo.source_status)::varchar AS status,
        fo.order_date,
        fo.symbol,
        fo.source_table
    FROM failed_orders_raw fo
    LEFT JOIN eq_fo_charter.hold_orders ho
        ON ho.oms_order_no::varchar = fo.order_no
        AND fo.source_table != 'hold_orders'  -- avoid self join on hold rows
),

success_orders AS (
    SELECT client_id, SUM(cnt) AS success_count
    FROM (
        SELECT client_id::varchar AS client_id, COUNT(*) AS cnt
        FROM eq_summary.order_summary
        WHERE traded_qty > 0
        GROUP BY 1

        UNION ALL

        SELECT eq_client_id::varchar, COUNT(*)
        FROM eq_mo_oms.eq_orders
        WHERE eq_total_traded_qty > 0
          AND eq_cf_flag != '-1'
          AND eq_msg_code = '2222'
        GROUP BY 1

        UNION ALL

        SELECT drv_client_id::varchar, COUNT(*)
        FROM eq_mo_oms.drv_orders
        WHERE drv_total_traded_qty > 0
          AND drv_cf_flag != '-1'
          AND drv_msg_code = '2222'
        GROUP BY 1
    ) x
    GROUP BY 1
)

SELECT
    b.pml_user_id                                           AS user_id,
    b.readiness_date,
    COALESCE(so.success_count, 0)                          AS success_orders,
    COUNT(fo.order_no)                                     AS failure_orders,
    COUNT(CASE WHEN fo.status IN ('Cancelled', 'C') THEN 1 END) AS cancelled_orders,
    COUNT(CASE WHEN fo.status IN ('Rejected',  'R') THEN 1 END) AS rejected_orders,
    CASE WHEN COALESCE(so.success_count, 0) > 0 THEN 1 ELSE 0
    END                                                    AS mtu_flag,
    MAX(fo.order_date)                                     AS last_failed_order_date,
    MAX(fo.symbol)                                         AS symbol_name_last_failed,

    -- Validation flags
    MAX(CASE WHEN fo.source_table IN ('eq_orders','drv_orders') THEN 1 ELSE 0 END) AS in_live_table,
   -- MAX(CASE WHEN fo.source_table = 'hold_orders'               THEN 1 ELSE 0 END) AS in_hold_table,
    MAX(CASE WHEN fo.source_table = 'order_summary'             THEN 1 ELSE 0 END) AS in_order_summary

FROM base b
LEFT JOIN failed_orders fo
    ON fo.client_id = b.pml_user_id
LEFT JOIN success_orders so
    ON so.client_id = b.pml_user_id
GROUP BY b.pml_user_id, b.readiness_date, so.success_count
HAVING COALESCE(so.success_count, 0) = 0
ORDER BY b.pml_user_id
limit 100000
