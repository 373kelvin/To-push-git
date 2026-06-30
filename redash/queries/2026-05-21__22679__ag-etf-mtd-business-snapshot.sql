-- Redash query export
-- id: 22679
-- name: AG : ETF MTD Business Snapshot
-- created_at: 2026-05-21T17:34:52.920Z
-- updated_at: 2026-05-21T21:19:06.280Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH etf_hist AS (
    SELECT client_id::varchar AS user_id, good_till_days_date::date AS order_day,
           exch_order_no::varchar AS exch_order_no, traded_qty * avg_traded_price AS turnover
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF' AND traded_qty > 0
      AND to_char(good_till_days_date::date,'yyyy-mm') = to_char(current_date,'yyyy-mm')
      AND good_till_days_date::date <= current_date
),
etf_live AS (
    SELECT eq_client_id::varchar AS user_id, eq_good_till_date::date AS order_day,
           eq_exch_order_no::varchar AS exch_order_no, eq_total_traded_qty * eq_avg_price AS turnover
    FROM eq_mo_oms.eq_orders
    WHERE eq_exch_instrument_type = 'ETF' AND eq_total_traded_qty > 0
      AND eq_cf_flag != '-1' AND eq_msg_code = '2222'
      AND eq_good_till_date::date = current_date
),
combined AS (SELECT * FROM etf_hist UNION ALL SELECT * FROM etf_live),
new_sips AS (
    SELECT COUNT(*) AS cnt FROM (
        SELECT b.sip_id, MIN(c.order_creation_time::date) AS first_date
        FROM eq_fo.sip_order b
        JOIN eq_summary.order_summary c ON b.order_id = c.order_no
        WHERE c.exch_instrument_type = 'ETF' AND c.platform_name = 'system-sip' AND c.traded_qty > 0
        GROUP BY 1
    ) x WHERE first_date >= date_trunc('month', current_date)::date
)
SELECT
    COUNT(DISTINCT user_id) AS total_users,
    COUNT(DISTINCT exch_order_no) AS sum_orders,
    ROUND(SUM(turnover) / 10000000.0, 2) AS sum_turnover_cr,
    (SELECT cnt FROM new_sips) AS new_sips_mtd,
    (SELECT ROUND(SUM(holding_quantity * close_price) / 10000000.0, 2)
     FROM analytics_team.rms_client_security_limit_master
     WHERE isin LIKE 'INF%' AND holding_quantity > 0) AS aum_cr
FROM combined;
