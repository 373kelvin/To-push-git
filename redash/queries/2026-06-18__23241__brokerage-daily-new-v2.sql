-- Redash query export
-- id: 23241
-- name: Brokerage Daily NEW V2
-- created_at: 2026-06-18T19:50:52.336Z
-- updated_at: 2026-06-18T20:14:36.746Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- Monthly sum of all brokerage columns
select  
 
  date_trunc('month', daily.order_date)::date as month_start,
  
  sum(daily.total_revenue) as revenue,
  sum(daily.total_brokerage) as total_brokerage,
  sum(daily.fno_brokerage) as fno_brokerage,
  sum(daily.eq_brokerage) as eq_brokerage,
  sum(daily.mtf_brokerage) as mtf_brokerage,
  sum(daily.mtf_interest) as mtf_interest,
  sum(daily.etf_brokerage) as etf_brokerage,
  sum(daily.int_brokerage) as int_brokerage,
  sum(daily.t5_brokerage) as t5_brokerage
  
from (
  select  
    client_id as user_id,
    equity_ucc as ucc,  
    traded_date as order_date,
    sum(turnover) as total_revenue,
    sum(brokerage) as total_brokerage,
      
    sum(case when main_product = 'FNO' then brokerage else 0 end) as fno_brokerage,
    sum(case when main_product = 'Equity' and sub_product not in ('MTF') 
        then brokerage else 0 end) as eq_brokerage,
      
    sum(case when sub_product = 'MTF' then brokerage else 0 end) as mtf_brokerage,
    sum(i.interest_charges) as mtf_interest,
      
    sum(case when etf_flag = 1 then brokerage else 0 end) as etf_brokerage,
      
    sum(case when sub_product = 'Intraday' then brokerage else 0 end) as int_brokerage,
      
    sum(case when sub_product = 'T5' then brokerage else 0 end) as t5_brokerage
    
    from analytics_team.pml_product_orders_brokerage_table_daily a
    left join mf_paytmmoney.user_onboarding_details u 
      on a.client_id = u.user_id::varchar
    left join dbo.staging_accrual_charges_mtf_history i 
      on u.equity_ucc = i.ucc 
      and a.traded_date = i.dpc_date::date
    
    group by 1, 2, 3
) daily

group by 1
order by month_start desc
limit 12
