-- Redash query export
-- id: 21463
-- name: PNL data for closed pos
-- created_at: 2026-03-18T05:10:35.769Z
-- updated_at: 2026-06-27T21:11:08.194Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
--select sum(buy_value)as b , sum(sell_value) as s from (

SELECT
    --trade_date (CASE WHEN trade_date is null and symbol='TOTAL' then trade_ date ELSE 0 END) AS PNL
    trade_date,
    symbol,
    buy_qty,
    ROUND(buy_value, 2)    AS buy_value,
    sell_qty,
    ROUND(sell_value, 2)   AS sell_value,
    ROUND(realised_pnl, 2) AS realised_pnl
FROM
(
    -- BUY ROWS
    SELECT
        b.trade_date,
        b.symbol,
        b.traded_qty                                    AS buy_qty,
        b.traded_qty * b.avg_traded_price               AS buy_value,
        NULL                                            AS sell_qty,
        NULL                                            AS sell_value,
        NULL                                            AS realised_pnl
    FROM
    (
        SELECT
            client_id,
            symbol,
            CAST(good_till_days_date AS DATE)           AS trade_date,
            traded_qty,
            avg_traded_price,
            ROW_NUMBER() OVER (PARTITION BY client_id, symbol ORDER BY good_till_days_date) AS seq
        FROM eq_summary.order_summary
        WHERE status   = 'Traded'
          AND segment  = 'E'
          AND txn_type = 'B'
          AND product NOT IN ('I','B','V')
          AND traded_qty > 0
          AND client_id = '1230916008'
    ) b

    UNION ALL

    -- SELL ROWS (with realised P&L via FIFO matched buy price)
    SELECT
        s.trade_date,
        s.symbol,
        NULL                                                        AS buy_qty,
        NULL                                                        AS buy_value,
        s.traded_qty                                                AS sell_qty,
        s.traded_qty * s.avg_traded_price                           AS sell_value,
        (s.avg_traded_price - b.avg_traded_price) * s.traded_qty   AS realised_pnl
    FROM
    (
        SELECT
            client_id,
            symbol,
            CAST(good_till_days_date AS DATE)           AS trade_date,
            traded_qty,
            avg_traded_price,
            ROW_NUMBER() OVER (PARTITION BY client_id, symbol ORDER BY good_till_days_date) AS seq
        FROM eq_summary.order_summary
        WHERE status   = 'Traded'
          AND segment  = 'E'
          AND txn_type = 'S'
          AND product NOT IN ('I','B','V')
          AND traded_qty > 0
          AND client_id = '1230916008'
    ) s
    LEFT JOIN
    (
        SELECT
            client_id,
            symbol,
            avg_traded_price,
            ROW_NUMBER() OVER (PARTITION BY client_id, symbol ORDER BY good_till_days_date) AS seq
        FROM eq_summary.order_summary
        WHERE status   = 'Traded'
          AND segment  = 'E'
          AND txn_type = 'B'
          AND product NOT IN ('I','B','V')
          AND traded_qty > 0
          AND client_id = '1230916008'
    ) b
    ON  s.client_id = b.client_id
    AND s.symbol    = b.symbol
    AND s.seq       = b.seq

    UNION ALL

    -- TOTAL ROW
    SELECT
        NULL        AS trade_date,
        'TOTAL'     AS symbol,
        NULL        AS buy_qty,
        NULL        AS buy_value,
        NULL        AS sell_qty,
        NULL        AS sell_value,
        SUM((s.avg_traded_price - b.avg_traded_price) * s.traded_qty) AS realised_pnl
    FROM
    (
        SELECT
            client_id,
            symbol,
            traded_qty,
            avg_traded_price,
            ROW_NUMBER() OVER (PARTITION BY client_id, symbol ORDER BY good_till_days_date) AS seq
        FROM eq_summary.order_summary
        WHERE status   = 'Traded'
          AND segment  = 'E'
          AND txn_type = 'S'
          AND product NOT IN ('I','B','V')
          AND traded_qty > 0
          AND client_id = '1230916008'
    ) s
    LEFT JOIN
    (
        SELECT
            client_id,
            symbol,
            avg_traded_price,
            ROW_NUMBER() OVER (PARTITION BY client_id, symbol ORDER BY good_till_days_date) AS seq
        FROM eq_summary.order_summary
        WHERE status   = 'Traded'
          AND segment  = 'E'
          AND txn_type = 'B'
          AND product NOT IN ('I','B','V')
          AND traded_qty > 0
          AND client_id = '1230916008'
    ) b
    ON  s.client_id = b.client_id
    AND s.symbol    = b.symbol
    AND s.seq       = b.seq

) final



ORDER BY trade_date DESC NULLS FIRST, symbol
--)
