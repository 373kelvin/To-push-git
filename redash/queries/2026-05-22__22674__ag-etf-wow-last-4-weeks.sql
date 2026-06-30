-- Redash query export
-- id: 22674
-- name: AG : ETF WoW Last 4 Weeks
-- created_at: 2026-05-21T17:34:24.646Z
-- updated_at: 2026-05-22T05:09:22.544Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH daily AS (
    SELECT trade_date, client_id, exch_order_no
    FROM (
        SELECT good_till_days_date::date AS trade_date,
               client_id::varchar AS client_id,
               exch_order_no::varchar AS exch_order_no
        FROM eq_summary.order_summary
        WHERE exch_instrument_type = 'ETF'
          AND traded_qty > 0
          AND good_till_days_date::date >= DATEADD(week, -5, DATE_TRUNC('week', CURRENT_DATE))
          AND good_till_days_date::date <= CURRENT_DATE

        UNION ALL

        SELECT eq_good_till_date::date,
               eq_client_id::varchar,
               eq_exch_order_no::varchar
        FROM eq_mo_oms.eq_orders
        WHERE eq_exch_instrument_type = 'ETF'
          AND eq_total_traded_qty > 0
          AND eq_cf_flag != '-1'
          AND eq_msg_code = '2222'
          AND eq_good_till_date::date = CURRENT_DATE
    ) x
),

weekly AS (
    SELECT
        DATE_TRUNC('week', trade_date)::date AS week_start,
        COUNT(DISTINCT client_id) AS users,
        COUNT(DISTINCT exch_order_no) AS orders
    FROM daily
    GROUP BY 1
),

final AS (
    SELECT
        week_start,
        users,
        orders,
        ROUND(
            100.0 * (users - LAG(users) OVER (ORDER BY week_start))
            / NULLIF(LAG(users) OVER (ORDER BY week_start), 0),
            1
        ) AS users_wow_pct,

        ROUND(
            100.0 * (orders - LAG(orders) OVER (ORDER BY week_start))
            / NULLIF(LAG(orders) OVER (ORDER BY week_start), 0),
            1
        ) AS orders_wow_pct
    FROM weekly
)

SELECT *
FROM final
WHERE week_start >= DATEADD(week, -4, DATE_TRUNC('week', CURRENT_DATE))
ORDER BY week_start DESC;
