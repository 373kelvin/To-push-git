-- Redash query export
-- id: 20976
-- name: New Query
-- created_at: 2026-02-06T09:21:16.212Z
-- updated_at: 2026-02-06T09:21:16.212Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with turnover_cte as (
   select client_id::varchar as user_id ,
Sum(case when exchange = 'NSE' then traded_qty *avg_traded_price end ) as NSE_turnover,
Sum(case when exchange = 'BSE' then traded_qty *avg_traded_price end ) as BSE_turnover
from eq_summary.order_summary 
where traded_qty >0 
group by client_id
)

select a.user_id , enc_first_name , enc_last_name , enc_email , enc_mobile , isNULL(NSE_turnover,0) as NSE_turnover , isNULL(BSE_turnover,0) as BSE_turnover , first_trade_date
from analytics_team.ap_inspection a
left join mf_kyc.kyc_user_details b
on a.user_id = b.user_id 
left join turnover_cte c
on c.user_id = a.user_id
left join analytics_team.user_wise_onboarding d
on d.user_id = a.user_id
