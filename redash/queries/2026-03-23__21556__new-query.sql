-- Redash query export
-- id: 21556
-- name: New Query
-- created_at: 2026-03-23T07:47:44.797Z
-- updated_at: 2026-03-23T07:47:44.797Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
(select client_id::varchar as user_id,date(good_till_days_date) as order_date,
sum(case when traded_qty>0 then avg_traded_price*traded_qty end) as total_TO,
sum(case when segment='E' and product not in ('I','B','V','F') and traded_qty>0 then avg_traded_price*traded_qty end) as Eq_TO,
sum(case when segment='D' and traded_qty>0 then avg_traded_price*traded_qty end) as FO_TO,
sum(case when segment='E' and product in ('I','B','V') and traded_qty>0 then avg_traded_price*traded_qty end) as Int_TO,
sum(case when product_name = 'MTF' and traded_qty>0 then avg_traded_price*traded_qty end) as MTF_TO
from eq_summary.order_summary 
where date(order_date)>='2020-01-01' and traded_qty>0
group by 1,2)
