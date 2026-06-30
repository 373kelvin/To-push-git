-- Redash query export
-- id: 22131
-- name: D0 line 1
-- created_at: 2026-04-23T15:32:00.922Z
-- updated_at: 2026-04-23T17:49:34.433Z
-- tags: (none)
-- categories: mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH todays_dtu AS (
    SELECT COUNT(DISTINCT client_id) AS cnt
    FROM (
        SELECT eq_client_id AS client_id
        FROM   eq_mo_oms.eq_orders
        WHERE  eq_total_traded_qty > 0
          AND  eq_cf_flag  != '-1'
          AND  eq_msg_code  = '2222'
          AND  eq_good_till_date::date = CURRENT_DATE::date
        GROUP BY 1
        UNION ALL
        SELECT drv_client_id AS client_id
        FROM   eq_mo_oms.drv_orders
        WHERE  drv_total_traded_qty > 0
          AND  drv_cf_flag  != '-1'
          AND  drv_msg_code  = '2222'
          AND  drv_good_till_date::date = CURRENT_DATE::date
        GROUP BY 1
    )
),

todays_dtu_mtf_activated AS (
    SELECT COUNT(DISTINCT client_id) AS cnt
    FROM (
        SELECT eq_client_id AS client_id
        FROM   eq_mo_oms.eq_orders
        WHERE  eq_total_traded_qty > 0
          AND  eq_cf_flag  != '-1'
          AND  eq_msg_code  = '2222'
          AND  eq_good_till_date::date = CURRENT_DATE::date
        GROUP BY 1
        UNION ALL
        SELECT drv_client_id AS client_id
        FROM   eq_mo_oms.drv_orders
        WHERE  drv_total_traded_qty > 0
          AND  drv_cf_flag  != '-1'
          AND  drv_msg_code  = '2222'
          AND  drv_good_till_date::date = CURRENT_DATE::date
        GROUP BY 1
    )
    WHERE client_id::varchar IN (
        SELECT user_id::varchar
        FROM   mf_paytmmoney.ir_users
        WHERE  sub_product    = 'MTF'
          AND  status         = 'ACTIVE'
          AND  readiness_date IS NOT NULL
    )
),

todays_dtu_mtf_traded AS (
    SELECT COUNT(DISTINCT client_id) AS cnt
    FROM (
        SELECT DISTINCT eq_client_id::varchar AS client_id
        FROM   eq_mo_oms.eq_orders
        WHERE  eq_total_traded_qty > 0
          AND  eq_msg_code   = 2222
          AND  eq_product_id = 'F'
          AND  eq_cf_flag   != '-1'
          AND  eq_good_till_date::date = CURRENT_DATE::date
    )
),

ir_users_today AS (
    SELECT COUNT(DISTINCT user_id) AS cnt
    FROM   mf_paytmmoney.ir_users
    WHERE  financial_product   = 'EQUITY'
      AND  sub_product         = 'CASH'
      AND  readiness_date::date = CURRENT_DATE::date
),

mtu_today AS (
    SELECT COUNT(DISTINCT client_id) AS cnt
    FROM (
        SELECT DISTINCT client_id::varchar AS client_id
        FROM   eq_summary.order_summary
        WHERE  traded_qty > 0
          AND  good_till_days_date::date >= to_char(CURRENT_DATE::date, 'yyyy-mm-01')
        UNION ALL
        SELECT DISTINCT eq_client_id::varchar AS client_id
        FROM   eq_mo_oms.eq_orders
        WHERE  eq_total_traded_qty > 0
          AND  eq_cf_flag  != '-1'
          AND  eq_msg_code  = '2222'
          AND  eq_good_till_date::date = CURRENT_DATE::date
        GROUP BY 1
        UNION ALL
        SELECT DISTINCT drv_client_id::varchar AS client_id
        FROM   eq_mo_oms.drv_orders
        WHERE  drv_total_traded_qty > 0
          AND  drv_cf_flag  != '-1'
          AND  drv_msg_code  = '2222'
          AND  drv_good_till_date::date = CURRENT_DATE::date
        GROUP BY 1
    )
),

lmtu_cte AS (
    SELECT DISTINCT good_till_days_date::date AS trade_dt
    FROM   eq_summary.order_summary
    WHERE  good_till_days_date::date >= to_char(CURRENT_DATE::date, 'yyyy-mm-01')
      AND  traded_qty > 0
    UNION ALL
    SELECT DISTINCT eq_good_till_date::date AS trade_dt
    FROM   eq_mo_oms.eq_orders
    WHERE  eq_total_traded_qty > 0
      AND  eq_cf_flag  != '-1'
      AND  eq_msg_code  = '2222'
      AND  eq_good_till_date::date = CURRENT_DATE
    UNION ALL
    SELECT DISTINCT drv_good_till_date::date AS trade_dt
    FROM   eq_mo_oms.drv_orders
    WHERE  drv_total_traded_qty > 0
      AND  drv_cf_flag  != '-1'
      AND  drv_msg_code  = '2222'
      AND  drv_good_till_date::date = CURRENT_DATE
),

lmtu_cte1 AS (
    SELECT trade_dt,
           ROW_NUMBER() OVER (ORDER BY trade_dt) AS rnk
    FROM (
        SELECT DISTINCT good_till_days_date::date AS trade_dt
        FROM   eq_summary.order_summary
        WHERE  to_char(good_till_days_date::date, 'mm-yyyy') =
               to_char(CURRENT_DATE - INTERVAL '1 month', 'mm-yyyy')
    ) a
),

lmtu_end_date1 AS (
    SELECT concat(
               to_char(trade_dt, 'yyyy-mm-dd'),
               to_char(CURRENT_TIMESTAMP + INTERVAL '5 hours 30 minutes', ' HH24:MI:SS')
           )::timestamp AS end_dt
    FROM   lmtu_cte1
    WHERE  rnk = (SELECT COUNT(DISTINCT trade_dt) FROM lmtu_cte)

    UNION ALL

    SELECT MAX(concat(
               to_char(good_till_days_date, 'yyyy-mm-dd'),
               to_char(CURRENT_TIMESTAMP + INTERVAL '5 hours 30 minutes', ' HH24:MI:SS')
           )::timestamp)
    FROM   eq_summary.order_summary
    WHERE  to_char(good_till_days_date::date, 'mm-yyyy') =
           to_char(CURRENT_DATE - INTERVAL '1 month', 'mm-yyyy')
),

lmtu_end_date AS (
    SELECT MIN(end_dt) AS end_dt
    FROM   lmtu_end_date1
),

lmtu_today AS (
    SELECT COUNT(DISTINCT client_id::varchar) AS cnt
    FROM   eq_summary.order_summary
    WHERE  traded_qty > 0
      AND  order_date_time >= to_char(CURRENT_DATE - INTERVAL '1 month', 'yyyy-mm-01 00:00:00')::timestamp
      AND  order_date_time <= (SELECT end_dt FROM lmtu_end_date)
)

SELECT
    (SELECT cnt FROM todays_dtu)              AS todays_dtu,
    (SELECT cnt FROM todays_dtu_mtf_activated) AS todays_dtu_mtf_activated,
    (SELECT cnt FROM todays_dtu_mtf_traded)   AS todays_dtu_mtf_traded,
    (SELECT cnt FROM ir_users_today)          AS ir_users_today,
    (SELECT cnt FROM mtu_today)               AS mtu_today,
    (SELECT cnt FROM lmtu_today)              AS lmtu_till_time;
