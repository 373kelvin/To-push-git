-- Redash query export
-- id: 21793
-- name: 2nd April dbo.TRADE1_C
-- created_at: 2026-04-06T14:24:43.030Z
-- updated_at: 2026-04-06T14:25:08.263Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 162
SELECT 
    COUNT(*) AS total_trades,

    SUM(total_brokerage) AS total_brokerage,

    SUM(CASE 
        WHEN instrument_type IN ('FUTIDX','FUTSTK','BSXFUT','BKXFUT') 
        THEN total_brokerage ELSE 0 
    END) AS futures_brokerage,

    SUM(CASE 
        WHEN instrument_type IN ('OPTIDX','OPTSTK','BKXOPT') 
        THEN total_brokerage ELSE 0 
    END) AS options_brokerage,

    SUM(total_brokerage) 
    - (
        SUM(CASE 
            WHEN instrument_type IN ('FUTIDX','FUTSTK','BSXFUT','BKXFUT') 
            THEN total_brokerage ELSE 0 
        END)
        +
        SUM(CASE 
            WHEN instrument_type IN ('OPTIDX','OPTSTK','BKXOPT') 
            THEN total_brokerage ELSE 0 
        END)
      ) AS equity_brokerage

FROM dbo.TRADE1_C
WHERE trade_date >= '2026-04-02 00:00:00'
  AND trade_date <  '2026-04-03 00:00:00';
