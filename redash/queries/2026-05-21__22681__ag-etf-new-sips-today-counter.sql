-- Redash query export
-- id: 22681
-- name: AG : ETF New SIPs Today Counter
-- created_at: 2026-05-21T17:35:48.964Z
-- updated_at: 2026-05-21T17:35:55.891Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT COUNT(*) AS new_sips_today
FROM (
    SELECT b.sip_id, MIN(c.order_creation_time::date) AS first_date
    FROM eq_fo.sip_order b
    JOIN eq_summary.order_summary c ON b.order_id = c.order_no
    WHERE c.exch_instrument_type = 'ETF'
      AND c.platform_name = 'system-sip'
      AND c.traded_qty > 0
      AND c.status = 'Traded'
    GROUP BY 1
) x
WHERE first_date = CURRENT_DATE;
