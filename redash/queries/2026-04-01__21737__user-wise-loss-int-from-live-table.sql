-- Redash query export
-- id: 21737
-- name: user wise loss INT from live table
-- created_at: 2026-04-01T10:24:13.485Z
-- updated_at: 2026-04-01T10:24:13.485Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH intraday_open_positions AS (
    SELECT
        eq_client_id::varchar              AS user_id,
        eq_custom_symbol::varchar          AS symbol,
        eq_buy_sell_ind::varchar           AS buy_sell,
        eq_total_traded_qty::int           AS traded_qty,
        eq_avg_price::float                AS avg_price,
        eq_ref_ltp::float                  AS ltp,
        eq_product_id::varchar             AS product_type,
        eq_cf_flag,
        eq_ord_status::varchar             AS ord_status,
        date(eq_good_till_date)            AS order_date,

        CASE
            WHEN eq_buy_sell_ind = 'B'
            THEN (eq_ref_ltp::float - eq_avg_price::float) * eq_total_traded_qty::int
            WHEN eq_buy_sell_ind = 'S'
            THEN (eq_avg_price::float - eq_ref_ltp::float) * eq_total_traded_qty::int
        END AS unrealized_pnl

    FROM eq_mo_oms.eq_orders

    WHERE
        date(eq_good_till_date) = date(GETDATE())
        AND eq_product_id = 'I'                  -- ✅ Intraday/MIS
        AND eq_ord_status = 'T'
        AND eq_total_traded_qty::int > 0
        AND eq_cf_flag = 0
),

loss_positions AS (
    SELECT *
    FROM intraday_open_positions
    WHERE unrealized_pnl < 0
)

SELECT
    user_id,
    COUNT(*)                                   AS loss_position_count,
    ROUND(SUM(unrealized_pnl), 2)              AS total_unrealized_loss,
    LISTAGG(symbol, ', ')
        WITHIN GROUP (ORDER BY unrealized_pnl) AS loss_symbols
FROM loss_positions
GROUP BY user_id
ORDER BY total_unrealized_loss ASC;
