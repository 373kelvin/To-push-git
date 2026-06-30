-- Redash query export
-- id: 22491
-- name: New Query
-- created_at: 2026-05-15T06:17:17.963Z
-- updated_at: 2026-05-15T06:17:17.963Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH brokerage AS (
    SELECT
        b.user_id::varchar                  AS client_id,
        a.exchange_order_no                AS exch_order_no,
        a.ucc,
        SUM(a.brokerage)                   AS brokerage
    FROM (
        SELECT
            ucc,
            exchange_order_no,
            brokerage,
            'FNO' AS source_segment
        FROM dbo.vw_cls_trade_fno
        WHERE brokerage IS NOT NULL
          AND trade_time::date BETWEEN '2026-03-01' AND '2026-03-31'
        UNION ALL
        SELECT
            ucc,
            exchange_order_no,
            brokerage,
            'EQ' AS source_segment
        FROM dbo.vw_cls_trade
        WHERE brokerage IS NOT NULL
          AND trade_time::date BETWEEN '2026-03-01' AND '2026-03-31'
    ) a
    LEFT JOIN mf_paytmmoney.user_onboarding_details b
        ON a.ucc = b.equity_ucc
    GROUP BY 1,2,3
),
order_base AS (
    SELECT
        os.client_id::varchar                    AS client_id,
        uod.equity_ucc                           AS ucc,
        os.exch_order_no,
        os.order_no,
        os.good_till_days_date::date             AS trade_date,
        os.exchange,
        CASE
            WHEN os.segment = 'E' THEN 'Equity'
            WHEN os.segment = 'D' THEN 'FNO'
            ELSE os.segment
        END AS segment,
        os.product,
        os.product_name,
        CASE
            WHEN os.segment = 'D'                                  THEN 'FNO'
            WHEN os.product_name = 'MTF'                           THEN 'MTF'
            WHEN os.segment = 'E' AND os.product IN ('I','B','V')  THEN 'INT'
            WHEN os.product = 'T'                                  THEN 'T5'
            WHEN os.product_name != 'MTF' AND os.segment = 'E'
                 AND os.product NOT IN ('I','B','V','F')           THEN 'DELIVERY'
            ELSE 'OTHER'
        END AS product_flag,
        CASE
            WHEN os.instrument = 'OPTIDX'          THEN 'OPTIDX'
            WHEN os.instrument = 'OPTSTK'          THEN 'OPTSTK'
            WHEN os.instrument = 'FUTSTK'          THEN 'FUTSTK'
            WHEN os.instrument = 'FUTIDX'          THEN 'FUTIDX'
            WHEN os.exch_instrument_type = 'ETF'   THEN 'ETF'
            WHEN os.segment = 'E'                  THEN 'DELIVERY'
            ELSE NULL
        END AS sub_product,
        os.txn_type,
        os.traded_qty,
        os.avg_traded_price,
        os.traded_qty * os.avg_traded_price       AS turnover,
        os.symbol,
        os.custom_symbol,
        os.isin,
        os.platform_name,
        os.channel,
        CASE
            WHEN LOWER(os.platform_name) LIKE '%sip%' THEN 1
            ELSE 0
        END AS is_sip
    FROM eq_summary.order_summary os
    LEFT JOIN mf_paytmmoney.user_onboarding_details uod
        ON os.client_id::varchar = uod.user_id::varchar
    WHERE os.traded_qty > 0
      AND os.good_till_days_date::date BETWEEN '2026-03-01' AND '2026-03-31'
),
final AS (
    SELECT
        CASE
            WHEN ob.product_flag = 'FNO'      THEN 'FNO Brokerage'
            WHEN ob.product_flag = 'DELIVERY' THEN 'EQ Delivery Brokerage'
            WHEN ob.product_flag = 'MTF'      THEN 'MTF Brokerage'
            WHEN ob.product_flag = 'INT'      THEN 'Intraday Brokerage'
            WHEN ob.product_flag = 'T5'       THEN 'T5 Brokerage'
            ELSE 'Other Brokerage'
        END                                      AS brokerage_type,
        COUNT(DISTINCT ob.client_id)             AS users,
        COUNT(DISTINCT ob.exch_order_no)         AS exch_orders,
        COUNT(DISTINCT ob.order_no)              AS og_orders,
        ROUND(SUM(br.brokerage), 2)              AS total_brokerage
    FROM order_base ob
    LEFT JOIN brokerage br
        ON ob.client_id     = br.client_id
       AND ob.exch_order_no = br.exch_order_no
    GROUP BY 1
),
combined AS (
    SELECT brokerage_type, users, exch_orders, og_orders, total_brokerage, 0 AS sort_order
    FROM final

    UNION ALL

    SELECT
        'TOTAL'                        AS brokerage_type,
        SUM(users)                     AS users,
        SUM(exch_orders)               AS exch_orders,
        SUM(og_orders)                 AS og_orders,
        ROUND(SUM(total_brokerage), 2) AS total_brokerage,
        1                              AS sort_order
    FROM final
)

SELECT brokerage_type, users, exch_orders, og_orders, total_brokerage
FROM combined
ORDER BY sort_order, total_brokerage DESC;
