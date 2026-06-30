-- Redash query export
-- id: 22699
-- name: New Query
-- created_at: 2026-05-22T15:18:07.001Z
-- updated_at: 2026-05-22T15:18:07.001Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- create table analytics_team.silver_order_summary as

WITH brokerage AS (

    SELECT
        b.user_id::varchar              AS client_id,
        a.exchange_order_no             AS exch_order_no,
        a.ucc,
        SUM(a.brokerage)                AS brokerage

    FROM (

        SELECT
            ucc,
            exchange_order_no,
            brokerage
        FROM dbo.vw_cls_trade_fno
        WHERE brokerage IS NOT NULL
          AND trade_time::date BETWEEN '2026-02-01' AND '2026-02-28'

        UNION ALL

        SELECT
            ucc,
            exchange_order_no,
            brokerage
        FROM dbo.vw_cls_trade
        WHERE brokerage IS NOT NULL
          AND trade_time::date BETWEEN '2026-02-01' AND '2026-02-28'

    ) a

    LEFT JOIN mf_paytmmoney.user_onboarding_details b
        ON a.ucc = b.equity_ucc

    GROUP BY 1,2,3
),

order_base AS (

    SELECT
        os.client_id::varchar                AS client_id,
        uod.equity_ucc                       AS ucc,

        os.exch_order_no,
        os.order_no,

        os.good_till_days_date::date        AS trade_date,
        os.exchange,
        os.segment,

        os.product,
        os.product_name,

        CASE
            WHEN os.product IN ('I','B','V') THEN 'Intraday'
            WHEN os.product IN ('H','C','M') THEN 'Delivery'
            WHEN os.product = 'F' THEN 'MTF'
            WHEN os.product = 'T' THEN 'T+5'
            ELSE os.product
        END AS product_name,

        os.status,
        os.off_mkt_flag,

        os.isin,
        os.instrument,
        os.symbol,
        os.custom_symbol,
        os.txn_type,

        os.platform,
        os.channel,

        -- ETF FLAG
        CASE
            WHEN os.exch_instrument_type = 'ETF' THEN 1
            ELSE 0
        END AS etf_flag,

        -- PLATFORM
        CASE
            WHEN os.platform = 'web' THEN 'Web'
            WHEN LOWER(os.platform) LIKE '%ptm%' THEN 'Mini'
            WHEN os.platform = 'system_sip' THEN 'System SIP'
            ELSE 'Main'
        END AS platform_name,

        -- INVESTMENT IDEAS
        CASE
            WHEN os.channel LIKE '%idea%' THEN 1
            ELSE 0
        END AS investment_ideas,

        os.traded_qty AS traded_qty,

        os.avg_traded_price AS avg_traded_price,

        os.traded_qty * os.avg_traded_price AS turnover,

        os.good_till_days_date::date AS good_till_days_date

    FROM eq_summary.order_summary os

    LEFT JOIN mf_paytmmoney.user_onboarding_details uod
        ON os.client_id::varchar = uod.user_id::varchar

    WHERE os.traded_qty > 0
      AND os.good_till_days_date::date
            BETWEEN '2026-02-01' AND '2026-02-28'

    GROUP BY
        os.client_id,
        uod.equity_ucc,
        os.exch_order_no,
        os.order_no,
        os.good_till_days_date,
        os.exchange,
        os.segment,
        os.product,
        os.product_name,
        os.status,
        os.off_mkt_flag,
        os.isin,
        os.instrument,
        os.symbol,
        os.custom_symbol,
        os.txn_type,
        os.platform,
        os.channel,
        os.exch_instrument_type,
        os.traded_qty,
        os.avg_traded_price
)

SELECT
    ob.*,
    br.brokerage

FROM order_base ob
LEFT JOIN brokerage br
    ON ob.client_id = br.client_id
   AND ob.exch_order_no = br.exch_order_no
   limit 1000
