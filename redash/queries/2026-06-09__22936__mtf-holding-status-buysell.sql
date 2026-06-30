-- Redash query export
-- id: 22936
-- name: MTF HOLDING status buy/sell
-- created_at: 2026-06-08T14:19:19.948Z
-- updated_at: 2026-06-09T20:19:06.429Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH trades AS (
    SELECT
        client_id,
        symbol,
        CAST(good_till_days_date AS DATE) AS trade_date,
        txn_type,
        traded_qty,
        avg_traded_price,
        ROW_NUMBER() OVER (PARTITION BY client_id, symbol ORDER BY good_till_days_date) AS rn
    FROM eq_summary.order_summary
    WHERE status    = 'Traded'
      AND segment   = 'E'
      AND product   IN ('F')
      AND traded_qty > 0
      AND client_id = '249493364'
),

-- cumulative buy and sell qty per symbol, ordered by date
cumulative AS (
    SELECT
        client_id,
        symbol,
        trade_date,
        txn_type,
        traded_qty,
        avg_traded_price,
        rn,
        SUM(CASE WHEN txn_type = 'B' THEN traded_qty ELSE 0 END)
            OVER (PARTITION BY client_id, symbol ORDER BY trade_date, rn
                  ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cum_buy,
        SUM(CASE WHEN txn_type = 'S' THEN traded_qty ELSE 0 END)
            OVER (PARTITION BY client_id, symbol ORDER BY trade_date, rn
                  ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cum_sell
    FROM trades
),

-- tag each row with a "holding cycle" number
-- cycle increments every time cum_sell catches up to cum_buy (full exit)
-- we detect full exit as the last sell row where cum_sell = cum_buy
cycle_tagged AS (
    SELECT
        *,
        -- running count of full exits BEFORE this row = cycle number
        SUM(CASE
                WHEN txn_type = 'S' AND cum_sell = cum_buy THEN 1
                ELSE 0
            END)
            OVER (PARTITION BY client_id, symbol ORDER BY trade_date, rn
                  ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS cycle_num
    FROM cumulative
),

-- per cycle: first buy date = entry, last sell date where full exit = exit
holding_periods AS (
    SELECT
        client_id,
        symbol,
        COALESCE(cycle_num, 0)          AS cycle,
        MIN(CASE WHEN txn_type = 'B' THEN trade_date END) AS entry_date,
        MAX(CASE WHEN txn_type = 'S' AND cum_sell = cum_buy THEN trade_date END) AS exit_date,
        SUM(CASE WHEN txn_type = 'B' THEN traded_qty ELSE 0 END) AS total_buy_qty,
        SUM(CASE WHEN txn_type = 'S' THEN traded_qty ELSE 0 END) AS total_sell_qty
    FROM cycle_tagged
    GROUP BY client_id, symbol, COALESCE(cycle_num, 0)
)

SELECT
    client_id,
    symbol,
    cycle                                                       AS holding_cycle,
    entry_date,
    exit_date,
    DATEDIFF('day', entry_date, exit_date)                      AS holding_days,
    total_buy_qty,
    total_sell_qty,
    CASE
        WHEN exit_date IS NULL THEN 'OPEN'
        ELSE 'CLOSED'
    END                                                         AS position_status
FROM holding_periods
ORDER BY symbol, holding_cycle
