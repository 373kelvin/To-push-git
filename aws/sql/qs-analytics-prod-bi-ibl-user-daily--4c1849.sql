-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-ibl_user_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-ibl_user_daily
-- fetched_at: 2026-06-30 04:14:15
--
truncate table ibl_db.ibl_user_daily;
insert into
  ibl_db.ibl_user_daily
select
date(good_till_days_date) as day,
'NA' as Indie_Customer_Id,
ibl.user_id as Paytm_Customer_Id,
enc_first_name as Customer_enc_first_name,
enc_last_name as Customer_enc_last_name,
ir_ready::date as PML_Account_Opening_date,
e.status as Account_Status,
'NA' as Login_flag,
count(exch_order_no) as total_trades_executed,
count(case when txn_type = 'B' then exch_order_no else null end) as Total_buy_trades,
count(case when txn_type = 'S' then exch_order_no else null end) as total_sell_trades,
count(case when PRODUCT='M' then exch_order_no end) as fno_trades,
count(case when txn_type = 'B' and PRODUCT='M' then exch_order_no end) as fno_trades_buy,
count(case when txn_type = 'S' and PRODUCT='M' then exch_order_no end) as fno_trades_sell,
count(case when PRODUCT='C' then exch_order_no end) as delivery_trades,
count(case when txn_type = 'B' and PRODUCT='C' then exch_order_no end) as delivery_trades_buy,
count(case when txn_type = 'S' and PRODUCT='C' then exch_order_no end) as delivery_trades_sell,
count(case when PRODUCT in ('I','B','V') then exch_order_no end) as intraday_trades,
count(case when txn_type = 'B' and PRODUCT in ('I','B','V') then exch_order_no end) as intraday_trades_buy,
count(case when txn_type = 'S' and PRODUCT in ('I','B','V') then exch_order_no end) as intraday_trades_sell,
 'NA' as other_trades,
 'NA' as others_buy_trades,
 'NA' as others_sell_trades,
sum(brokerage) as paytm_earnings,
sum(brokerage)/2 as IBL_earnings,
(Subscription_Yearly+Subscription_monthly) as Platform_Fees_charged_by_paytm,
(Subscription_Yearly+Subscription_monthly)/2 as IBL_Commission_on_Platform_Fees,
sum(brokerage)/2 + (Subscription_Yearly+Subscription_monthly)/2 as Total_Commission_for_IBL
from
(select cast(user_id as bigint) as user_id  from mf_paytmmoney.user_onboarding_journey where onboarding_step = 'PRODUCT_OPTED_IN' AND remarks like '%ibl%'
) ibl
left join
(select txn_type,product,client_id,good_till_days_date,exch_order_no from eq_summary.order_summary where traded_qty > 0 and status = 'Traded' ) os on ibl.user_id = os.client_id
left join
(select exchange_order_no, sum(BROKERAGE) as brokerage from dbo.vw_cls_trade group by 1
union all
select exchange_order_no, sum(BROKERAGE) as brokerage from dbo.vw_cls_trade_fno group by 1
) c on os.exch_order_no=c.exchange_order_no
left join
(select user_id,enc_first_name,enc_last_name,enc_email from mf_paytmmoney.user_profiles ) b on ibl.user_id = b.user_id
left join analytics_team.user_wise_onboarding uwo on uwo.user_id = ibl.user_id
left join (select user_id, status from analytics_team.user_wise_onboarding) e on e.user_id = ibl.user_id
left join
(select to_char(B.updated_at,'YYYY-MM-DD') as month,
a.customer_id,
sum(case when C.name='Subscription Yearly' and C.duration='YEARLY' then amount_debited else 0 end) as Subscription_Yearly,
sum(case when C.name='Subscription Monthly' and C.duration='MONTHLY' and C.id not in (14,15) then amount_debited else 0 end) as Subscription_Monthly
from subscription.customer_subscription A
left join subscription.customer_payment B
ON A.id=B.customer_subscription_id
left join subscription.subscription_master C
ON A.subscription_master_id=C.id where amount_debited is not null and B.payment_status='PAYMENT_SUCCESS'
group by to_char(B.updated_at,'YYYY-MM-DD'),a.customer_id
order by to_char(B.updated_at,'YYYY-MM-DD') desc) subs on subs.customer_id = os.client_id and subs.month = to_char(good_till_days_date,'yyyy-mm-DD')
group by ibl.user_id, ir_ready, e.status, enc_first_name,enc_last_name,good_till_days_date,Subscription_Yearly,Subscription_monthly
order by ibl.user_id;
