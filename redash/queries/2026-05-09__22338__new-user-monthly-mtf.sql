-- Redash query export
-- id: 22338
-- name: New User Monthly MTF
-- created_at: 2026-05-09T21:33:51.422Z
-- updated_at: 2026-05-09T21:40:36.772Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select sum(new_users) from (

WITH historical_new_users AS (
    SELECT
        trade_date,
        COUNT(DISTINCT client_id) AS new_users
    FROM (
        SELECT
            client_id::varchar AS client_id,
            good_till_days_date::date AS trade_date,
            ROW_NUMBER() OVER (
                PARTITION BY client_id
                ORDER BY good_till_days_date::date
            ) AS rn
        FROM eq_summary.order_summary
        WHERE traded_qty > 0
          AND product = 'F'
    ) a
    WHERE rn = 1
    GROUP BY 1
),

today_live_new_users AS (
    SELECT COUNT(DISTINCT t.client_id) AS new_users
    FROM (
        SELECT DISTINCT eq_client_id::varchar AS client_id
        FROM eq_mo_oms.eq_orders
        WHERE eq_total_traded_qty > 0
          AND eq_cf_flag != '-1'
          AND eq_msg_code = '2222'
          AND eq_product_id = 'F'
          AND eq_good_till_date::date = CURRENT_DATE
    ) t
    LEFT JOIN (
        SELECT DISTINCT client_id::varchar AS client_id
        FROM eq_summary.order_summary
        WHERE traded_qty > 0
          AND product = 'F'
    ) h
        ON t.client_id = h.client_id
    WHERE h.client_id IS NULL
)

SELECT trade_date, new_users
FROM historical_new_users
WHERE DATE_TRUNC('month', trade_date) = DATE_TRUNC('month', CURRENT_DATE)
  AND trade_date < CURRENT_DATE

UNION ALL

SELECT CURRENT_DATE, new_users
FROM today_live_new_users

ORDER BY 1 DESC
)
