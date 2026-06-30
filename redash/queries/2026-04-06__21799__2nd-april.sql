-- Redash query export
-- id: 21799
-- name: 2nd April
-- created_at: 2026-04-06T14:57:04.738Z
-- updated_at: 2026-04-06T14:57:34.947Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH base AS (
    -- Equity table
    SELECT 
        exchange_order_no,
        brokerage,
        trade_time
    FROM dbo.vw_cls_trade
    

    UNION ALL

    -- FNO table
    SELECT 
        exchange_order_no,
        brokerage,
        trade_time
    FROM dbo.vw_cls_trade_fno
),

joined AS (
    SELECT 
        b.brokerage,
        o.segment,
        o.exch_instrument_type
    FROM base b
    LEFT JOIN eq_summary.order_summary o
        ON b.exchange_order_no = o.exch_order_no
    WHERE b.trade_time >= '2026-04-02 00:00:00'
      AND b.trade_time <  '2026-04-03 00:00:00'
)


SELECT 
    COUNT(*) AS total_trades,

    SUM(brokerage) AS total_brokerage,

    -- Equity
    SUM(CASE 
        WHEN segment = 'E' 
        THEN brokerage ELSE 0 
    END) AS equity_brokerage,

    -- Futures
    SUM(CASE 
        WHEN segment = 'D' 
         AND exch_instrument_type IN ('FUTIDX','FUTSTK')
        THEN brokerage ELSE 0 
    END) AS futures_brokerage,

    -- Options
    SUM(CASE 
        WHEN segment = 'D' 
         AND exch_instrument_type IN ('OPTIDX','OPTSTK')
        THEN brokerage ELSE 0 
    END) AS options_brokerage

FROM joined;
