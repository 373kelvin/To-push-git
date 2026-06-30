-- Redash query export
-- id: 22499
-- name: New Query
-- created_at: 2026-05-15T06:19:34.920Z
-- updated_at: 2026-05-15T06:19:34.920Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    vct.ucc,
    vct.exchange_order_no,
    vct.trade_time,
    vct.brokerage,
    osdet.client_id::varchar,
    osdet.segment,
    osdet.product,
    osdet.product_name
FROM dbo.vw_cls_trade vct
JOIN (
    SELECT DISTINCT equity_ucc, exch_order_no
    FROM eq_summary.order_summary os
    JOIN mf_paytmmoney.user_onboarding_details uod
        ON os.client_id::varchar = uod.user_id::varchar
    WHERE traded_qty > 0
      AND segment = 'E'
      AND product IN ('I', 'B', 'V')
) os ON vct.exchange_order_no = os.exch_order_no
     AND vct.ucc = os.equity_ucc
JOIN eq_summary.order_summary osdet
    ON vct.exchange_order_no = osdet.exch_order_no
WHERE vct.ucc = 'HD419518'
  AND date(vct.trade_time) BETWEEN '2026-03-01' AND '2026-03-31';
