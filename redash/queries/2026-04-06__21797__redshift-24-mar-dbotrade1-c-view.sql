-- Redash query export
-- id: 21797
-- name: redshift 24 mar dbo.TRADE1_C_vIEW
-- created_at: 2026-04-06T14:38:37.746Z
-- updated_at: 2026-04-06T14:38:37.746Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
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

FROM dbo.TRADE1_C_vIEW
WHERE trade_date >= '2026-03-24 00:00:00'
  AND trade_date <  '2026-03-25 00:00:00';
