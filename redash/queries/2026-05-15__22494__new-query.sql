-- Redash query export
-- id: 22494
-- name: New Query
-- created_at: 2026-05-15T06:17:29.311Z
-- updated_at: 2026-05-15T06:17:29.311Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- Users in FNO orders but missing in FNO brokerage
SELECT DISTINCT
    a.client_id::varchar AS user_id,
    uod.equity_ucc
FROM eq_summary.order_summary a
LEFT JOIN mf_paytmmoney.user_onboarding_details uod
    ON a.client_id::varchar = uod.user_id::varchar
WHERE a.segment = 'D'
  AND a.traded_qty > 0
  AND date(a.good_till_days_date) BETWEEN '2026-03-01' AND '2026-03-31'

EXCEPT

SELECT DISTINCT
    b.user_id::varchar,
    a.ucc
FROM dbo.vw_cls_trade_fno a
LEFT JOIN mf_paytmmoney.user_onboarding_details b
    ON a.ucc = b.equity_ucc
WHERE date(a.trade_time) BETWEEN '2026-03-01' AND '2026-03-31';
