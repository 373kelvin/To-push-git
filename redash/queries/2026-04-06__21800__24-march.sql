-- Redash query export
-- id: 21800
-- name: 24 march
-- created_at: 2026-04-06T14:58:34.571Z
-- updated_at: 2026-04-06T14:58:34.571Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH base AS (
    SELECT 
        exchange_order_no,
        brokerage,
        trade_time
    FROM dbo.vw_cls_trade

    UNION ALL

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
    WHERE b.trade_time >= '2026-03-24 00:00:00'
      AND b.trade_time <  '2026-03-25 00:00:00'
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
