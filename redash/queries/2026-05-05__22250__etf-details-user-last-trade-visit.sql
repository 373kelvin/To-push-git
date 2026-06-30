-- Redash query export
-- id: 22250
-- name: ETF details user last trade , visit
-- created_at: 2026-05-05T06:09:20.152Z
-- updated_at: 2026-05-05T06:43:28.694Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH etf_trades AS (
    SELECT
        client_id::varchar AS user_id,
        LISTAGG(DISTINCT symbol, ', ') 
            WITHIN GROUP (ORDER BY good_till_days_date DESC) AS etf_details,
        MAX(good_till_days_date) AS etf_last_trade_date
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND traded_qty > 0
    GROUP BY client_id
),

latest_product AS (
    SELECT
        client_id::varchar AS user_id,
        MAX(good_till_days_date) AS max_trade_date,

        CASE
            WHEN MAX(good_till_days_date) = MAX(
                CASE WHEN segment = 'D'
                THEN good_till_days_date END
            ) THEN 'FNO'

            WHEN MAX(good_till_days_date) = MAX(
                CASE WHEN exch_instrument_type = 'ETF'
                THEN good_till_days_date END
            ) THEN 'ETF'

            WHEN MAX(good_till_days_date) = MAX(
                CASE WHEN product_name = 'MTF'
                THEN good_till_days_date END
            ) THEN 'MTF'

            WHEN MAX(good_till_days_date) = MAX(
                CASE
                    WHEN segment = 'E'
                     AND (product_name IS NULL OR product_name <> 'MTF')
                     AND (exch_instrument_type IS NULL OR exch_instrument_type <> 'ETF')
                    THEN good_till_days_date
                END
            ) THEN 'Equity'

            ELSE 'no_trade'
        END AS latest_product_flag

    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    GROUP BY client_id
)

SELECT
    a.user_id,
    e.etf_details,
    e.etf_last_trade_date::date,
    l.latest_product_flag AS user_last_trade_product,
    a.last_trade_date,
    a.last_visited_date
FROM analytics_team.ever_traded_users_behavoiour4 a
JOIN etf_trades e
    ON a.user_id::varchar = e.user_id
LEFT JOIN latest_product l
    ON a.user_id::varchar = l.user_id
    limit 1000000
