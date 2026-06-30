-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-pml_product_orders_brokerage_table_v1
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-pml_product_orders_brokerage_table_v1
-- fetched_at: 2026-06-30 04:23:33
--
select * into analytics_team.pml_product_orders_brokerage_table_v1 from
(select client_id,
date(good_till_days_date) as traded_date, 
(case when segment='E' then 'Equity' else 'FNO' end) as main_product,
(case when (segment='E' and product in('I','B','V')) then 'Intraday'    
      when (segment='E' and product in('C','M','H')) then 'Delivery'
      when (segment='E' and product in('F')) then 'MTF'
      when (segment='E' and product in('T')) then 'T5'
       Else 'FNO' end) as sub_product,
(case when exch_instrument_type='ETF' then 1 else 0 end) as ETF_flag,
instrument,
off_mkt_flag,
exchange,
(case when isin is null then 'NA' else isin end) as isin,
(case when custom_symbol is null then 'NA' else custom_symbol end) as custom_symbol,
txn_type,
(case 
when lower(platform_name) like '%web%' then 'Web'
when lower(platform_name) like '%paytm%' then 'mini'
when lower(platform_name) like '%system-sip%' then 'Stock_sip'
else 'Main' end) as platform,
(case when channel like 'idea%' then 1 else 0 end) as Investment_idea_flag,
original_order_type,
count(distinct exch_order_no ) as orders,
sum(brokerage) as brokerage,
sum(avg_traded_price*traded_qty)  as Turnover

from analytics_team.vw1_order_brokerage where traded_qty>0
group by 1,2,3,4,5,6,7,8,9,10,11,12,13,14)
