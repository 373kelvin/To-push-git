-- Redash query export
-- id: 23240
-- name: NEW BROKERAGE V2 Dt. 19 jun
-- created_at: 2026-06-18T18:34:26.307Z
-- updated_at: 2026-06-18T20:16:24.540Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--create table analytics_team.user_wise_brokerage_daily_v2 as

select  
client_id::bigint as user_id,
equity_ucc as ucc,  
traded_date as order_date,

--sum(turnover) as total_revenue,
sum(brokerage) as total_brokerage,
    
sum(case when main_product = 'FNO' then brokerage else 0 end) as fno_brokerage,

sum(case when main_product = 'Equity' and sub_product not in ('MTF') 
    then brokerage else 0 end) as eq_brokerage,
    
    
sum(case when sub_product = 'MTF' then brokerage else 0 end) as mtf_brokerage,
sum(i.interest_charges)as mtf_interest,
    

sum(case when etf_flag = 1 then brokerage else 0 end) as etf_brokerage,
    
sum(case when sub_product = 'Intraday' then brokerage else 0 end) as int_brokerage,
    
sum(case when sub_product = 'T5' then brokerage else 0 end) as t5_brokerage


from analytics_team.pml_product_orders_brokerage_table_daily a

left join mf_paytmmoney.user_onboarding_details u 
on a.client_id = u.user_id::varchar

left join dbo.staging_accrual_charges_mtf_history i 
on u.equity_ucc = i.ucc 
and a.traded_date = i.dpc_date::date

--where order_date = '2026-06-17'


group by 1, 2, 3
order by traded_date desc, user_id
