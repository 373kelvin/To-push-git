-- Redash query export
-- id: 22937
-- name: mtf avg holding days
-- created_at: 2026-06-08T14:19:41.215Z
-- updated_at: 2026-06-08T14:19:41.215Z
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
),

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

cycle_tagged AS (
    SELECT
        *,
        COALESCE(
            SUM(CASE
                    WHEN txn_type = 'S' AND cum_sell = cum_buy THEN 1
                    ELSE 0
                END)
                OVER (PARTITION BY client_id, symbol ORDER BY trade_date, rn
                      ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
        0) AS cycle_num
    FROM cumulative
),

holding_periods AS (
    SELECT
        client_id,
        symbol,
        cycle_num                                                                AS cycle,
        MIN(CASE WHEN txn_type = 'B' THEN trade_date END)                       AS entry_date,
        MAX(CASE WHEN txn_type = 'S' AND cum_sell = cum_buy THEN trade_date END) AS exit_date
    FROM cycle_tagged
    GROUP BY client_id, symbol, cycle_num
)

SELECT
    client_id,
    COUNT(*)                                                                     AS total_positions,
    COUNT(CASE WHEN exit_date IS NOT NULL THEN 1 END)                            AS closed_positions,
    COUNT(CASE WHEN exit_date IS NULL THEN 1 END)                                AS open_positions,
    ROUND(AVG(DATEDIFF('day', entry_date, COALESCE(exit_date, CURRENT_DATE))), 1) AS avg_holding_days,
    ROUND(AVG(CASE WHEN exit_date IS NOT NULL
                   THEN DATEDIFF('day', entry_date, exit_date) END), 1)          AS avg_holding_days_closed_only,
    ROUND(AVG(CASE WHEN exit_date IS NULL
                   THEN DATEDIFF('day', entry_date, CURRENT_DATE) END), 1)       AS avg_holding_days_open_only
FROM holding_periods
GROUP BY client_id
ORDER BY avg_holding_days DESC
limit 100000
