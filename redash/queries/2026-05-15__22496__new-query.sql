-- Redash query export
-- id: 22496
-- name: New Query
-- created_at: 2026-05-15T06:18:13.052Z
-- updated_at: 2026-05-15T06:18:13.052Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- extra user in brokerage not in orders
SELECT DISTINCT uod.user_id::varchar AS user_id, vct.ucc AS equity_ucc
FROM dbo.vw_cls_trade vct
JOIN (
    SELECT DISTINCT equity_ucc, exch_order_no
    FROM eq_summary.order_summary os
    JOIN mf_paytmmoney.user_onboarding_details uod
        ON os.client_id::varchar = uod.user_id::varchar
    WHERE os.traded_qty > 0
      AND os.segment = 'E'
      AND os.product IN ('I', 'B', 'V')
) os ON vct.exchange_order_no = os.exch_order_no
     AND vct.ucc = os.equity_ucc
JOIN mf_paytmmoney.user_onboarding_details uod
    ON vct.ucc = uod.equity_ucc
WHERE date(vct.trade_time) BETWEEN '2026-03-01' AND '2026-03-31'

EXCEPT

SELECT DISTINCT
    a.client_id::varchar AS user_id,
    uod.equity_ucc
FROM eq_summary.order_summary a
JOIN mf_paytmmoney.user_onboarding_details uod
    ON a.client_id::varchar = uod.user_id::varchar
WHERE a.segment = 'E'
  AND a.product IN ('I', 'B', 'V')
  AND a.traded_qty > 0
  AND date(a.good_till_days_date) BETWEEN '2026-03-01' AND '2026-03-31';
