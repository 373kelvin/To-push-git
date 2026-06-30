-- Redash query export
-- id: 21738
-- name: loss stats live data Avg.
-- created_at: 2026-04-01T10:24:37.328Z
-- updated_at: 2026-04-01T10:24:37.328Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- Check if P&L values look realistic
SELECT
    MIN(total_unrealized_loss)   AS worst_loss,
    MAX(total_unrealized_loss)   AS best_loss,
    AVG(total_unrealized_loss)   AS avg_loss,
    COUNT(*)                     AS total_users
FROM (
    SELECT
        user_id,
        ROUND(SUM(unrealized_pnl), 2) AS total_unrealized_loss
    FROM (
        SELECT
            eq_client_id::varchar AS user_id,
            CASE
                WHEN eq_buy_sell_ind = 'B'
                THEN (eq_ref_ltp::float - eq_avg_price::float) * eq_total_traded_qty::int
                WHEN eq_buy_sell_ind = 'S'
                THEN (eq_avg_price::float - eq_ref_ltp::float) * eq_total_traded_qty::int
            END AS unrealized_pnl
        FROM eq_mo_oms.eq_orders
        WHERE
            date(eq_good_till_date) = date(GETDATE())
            AND eq_product_id = 'I'
            AND eq_ord_status = 'T'
            AND eq_total_traded_qty::int > 0
            AND eq_cf_flag = 0
    ) t
    WHERE unrealized_pnl < 0
    GROUP BY user_id
) final
