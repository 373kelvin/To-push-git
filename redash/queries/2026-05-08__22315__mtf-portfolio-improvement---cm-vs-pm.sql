-- Redash query export
-- id: 22315
-- name: MTF Portfolio improvement - CM vs PM
-- created_at: 2026-05-08T07:18:51.806Z
-- updated_at: 2026-05-08T17:20:04.262Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH trading_day_cm AS (
SELECT trade_dt
FROM analytics_team.portfolio_team_trading_days
WHERE mnth = TO_CHAR(CURRENT_DATE, 'yyyy-mm')

UNION ALL

SELECT DISTINCT eq_good_till_date::date AS trade_dt
FROM eq_mo_oms.eq_orders
WHERE eq_total_traded_qty > 0
AND eq_cf_flag != '-1'
AND eq_msg_code = '2222'
AND eq_good_till_date::date = CURRENT_DATE::date
AND eq_product_id = 'F'
),

lmtd_date_ref AS (
SELECT MIN(end_dt) AS end_dt
FROM (
    SELECT CONCAT(
            TO_CHAR(trade_dt, 'yyyy-mm-dd'),
            TO_CHAR((CURRENT_TIMESTAMP + interval '5 hours 30 minutes'),' HH24:MI:SS')
           )::timestamp AS end_dt
    FROM analytics_team.portfolio_team_trading_days
    WHERE mnth = TO_CHAR(CURRENT_DATE - interval '1 month','yyyy-mm')
    AND rnk = (SELECT COUNT(*) FROM trading_day_cm)

    UNION ALL

    SELECT MAX(
            CONCAT(
                TO_CHAR(trade_dt, 'yyyy-mm-dd'),
                TO_CHAR((CURRENT_TIMESTAMP + interval '5 hours 30 minutes'),' HH24:MI:SS')
            )::timestamp
        ) AS end_dt
    FROM analytics_team.portfolio_team_trading_days
    WHERE mnth = TO_CHAR(CURRENT_DATE - interval '1 month','yyyy-mm')
) aa
),

cm_data AS (
SELECT ISNULL(b.user_type,'M0') AS user_type,
       COUNT(DISTINCT a.client_id) AS users
FROM (
        SELECT DISTINCT client_id::varchar AS client_id
        FROM eq_summary.order_summary
        WHERE traded_qty > 0
        AND good_till_days_date::date >= DATE(TO_CHAR(ADD_MONTHS(DATE(GETDATE()),0),'yyyy-mm-01'))
        AND product = 'F'

        UNION ALL

        SELECT eq_client_id AS client_id
        FROM eq_mo_oms.eq_orders
        WHERE eq_total_traded_qty > 0
        AND eq_cf_flag != '-1'
        AND eq_msg_code = '2222'
        AND eq_good_till_date::date = CURRENT_DATE::date
        AND eq_product_id = 'F'
        GROUP BY 1

        UNION ALL

        SELECT drv_client_id AS client_id
        FROM eq_mo_oms.drv_orders
        WHERE drv_total_traded_qty > 0
        AND drv_cf_flag != '-1'
        AND drv_msg_code = '2222'
        AND drv_good_till_date::date = CURRENT_DATE::date
        AND drv_product_id = 'F'
        GROUP BY 1
     ) a
LEFT JOIN (
        SELECT client_id, user_type
        FROM analytics_team.portfolio_team_cm_base
     ) b
ON a.client_id = b.client_id
GROUP BY 1
),

pm_data AS (
SELECT b.user_type,
       COUNT(a.client_id) AS users
FROM (
        SELECT DISTINCT client_id::varchar AS client_id
        FROM eq_summary.order_summary
        WHERE traded_qty > 0
        AND good_till_days_date::date >= DATE(TO_CHAR(ADD_MONTHS(DATE(GETDATE()),-1),'yyyy-mm-01'))
        AND good_till_days_date <= (SELECT end_dt FROM lmtd_date_ref)
        AND product = 'F'
     ) a
LEFT JOIN (
        SELECT client_id, user_type
        FROM analytics_team.portfolio_team_pm_base
     ) b
ON a.client_id = b.client_id
GROUP BY 1
)

SELECT CASE
           WHEN a.user_type = 'M0' THEN '     M0'
           WHEN a.user_type = 'M1_M2' THEN '    M1-M2'
           WHEN a.user_type = 'Repeat' THEN '   Repeat'
           WHEN a.user_type = 'Business_React' THEN '  Business React'
           WHEN a.user_type = 'Dormant' THEN ' Dormant'
       END AS user_type,
       b.users AS cm_users,
       a.users AS pm_users,
       ((ISNULL(b.users,0) - ISNULL(a.users,0)) / NULLIF(a.users,0)::float) * 100.0 AS variation
FROM pm_data a
LEFT JOIN cm_data b
ON a.user_type = b.user_type
ORDER BY 1;
