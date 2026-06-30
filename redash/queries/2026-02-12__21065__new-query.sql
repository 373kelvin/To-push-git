-- Redash query export
-- id: 21065
-- name: New Query
-- created_at: 2026-02-12T12:32:10.471Z
-- updated_at: 2026-02-12T12:32:10.471Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with aff_users as ( 

  select b.equity_ucc as ucc , first_trade_date as first_trade 
  from analytics_team.user_level_channel_new_attribution_table a
  join mf_paytmmoney.user_onboarding_details b
  on a.user_id = b.user_id 
  join analytics_team.user_wise_onboarding c
  on a.user_id = c.user_id
  where a.channel = 'Affiliate'
  and first_trade_date between '2025-12-01 00:00:00' and '2025-12-31 23:59:59'
  group by ucc , first_trade
  
) , 

 all_trades as (
   
  select ucc, trade_time, sum(brokerage) as lifetime_brokerage ,
  sum( case when trade_time < '2025-12-31 23:59:59' then brokerage end ) as DEC_Brokerage
  
  from 
  
  ( select ucc, trade_time::date , brokerage 
   from dbo.vw_cls_trade 
   where trade_time > '2025-12-01 00:00:00'
   
   UNION ALL 
   
   select ucc, trade_time::date , brokerage 
   from dbo.vw_cls_trade_fno
   where trade_time > '2025-12-01 00:00:00'
   )
group by ucc , trade_time 
) 

select count(distinct x.ucc) as user_no , sum(lifetime_brokerage) as lifetime_brokerage , sum(DEC_brokerage) as DEC_brokerage

from all_trades y
join aff_users x
on y.ucc = x.ucc
