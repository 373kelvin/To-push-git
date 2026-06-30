-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-HNI_Table
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-HNI_Table
-- fetched_at: 2026-06-30 04:38:56
--
truncate table analytics_team.hni_customers2

insert into analytics_team.hni_customers2
select a.client_id,
first_trade_date,
last_trade_month,
equity_transacting_month1,
delivery_orders,
intraday_orders,
FO_orders,
orders as total_eq_orders,
Delivery_stocks_traded,
Intraday_stocks_traded,
FO_stocks_traded,
total_stocks_traded ,
total_etf_Orders,
total_etf_amount,
invested_amount as total_trade_amount,
current_amount as eq_AUM,
(eq_AUM-total_trade_amount) as unrealised_profit,
total_payin_trxn,
total_payin_amount,
total_payout_trxn,
total_payout_amount,
Funds_added_last_3months,
(case when last_trade_month>=to_char(getdate()-60,'YYYY-MM') then 1 else 0 end) as Trade_done_last_2months,
IR_ready_date,
IPOs_applied,
brokerage,
CASE WHEN eq_AUM > 1500000 OR total_stocks_traded >= 500  THEN 'A++'
     WHEN (FO_orders BETWEEN 350 AND 499)  OR (eq_AUM BETWEEN 1000000 AND  1499999) OR (total_stocks_traded BETWEEN 300 AND 499)  THEN 'A+'
     WHEN (FO_orders BETWEEN 200 AND 349)  OR (eq_AUM BETWEEN 500000 AND  999999) OR (total_stocks_traded BETWEEN 200 AND 299)  THEN 'A'
     WHEN (FO_orders BETWEEN 1 AND 199)  OR (eq_AUM BETWEEN 1 AND  499999) OR (total_stocks_traded BETWEEN 0 AND 199)  THEN 'B'
            ELSE '' END AS Customer_Priority,
CASE WHEN (Customer_Priority = 'A+') OR (Customer_Priority = 'A') OR
(Customer_Priority = 'B') THEN 'Z'  ELSE '' END AS Z_Category
from
(select client_id,min(first_trade_date1) as first_trade_date,
max(to_char(last_trade_date1,'YYYY-MM')) as last_trade_month,
max(to_char(last_trade_date1,'YYYY-MM-DD')) as last_trade_date,
count(distinct equity_transacting_month) as equity_transacting_month1,
sum(case when (segment='E' and PRODUCT='C') then orders else 0 end) as delivery_orders,
sum(case when (segment='E' and PRODUCT in ('I','B','V')) then orders else 0 end) as Intraday_orders,
sum(case when segment='D' then orders else 0 end) as FO_orders,
sum(orders) as orders,
count(distinct case when (segment='E' and PRODUCT='C') then isin end) as Delivery_stocks_traded,
count(distinct case when (segment='E' and PRODUCT in ('I','B','V')) then isin end) as Intraday_stocks_traded,
count(distinct case when segment='D' then isin end) as FO_stocks_traded,
count(distinct isin) as total_stocks_traded
from
 (Select client_id, min(date(good_till_days_date)) as first_trade_date1 , max(date(good_till_days_date)) as last_trade_date1,
 segment, product, isin, count(distinct exch_order_no) as orders,
 to_char(good_till_days_date,'YYYY-MM') as equity_transacting_month from
 eq_summary.ORDER_SUMMARY where traded_qty>0 and date(good_till_days_date)<=date(getdate()-2)
group by client_id, segment, product, isin,PRODUCT,to_char(good_till_days_date,'YYYY-MM'))
group by client_id)a
left join
(select user_id, min(readiness_date) as IR_ready_date from
mf_paytmmoney.ir_users
where status='ACTIVE' and financial_product='EQUITY'
group by user_id)f
on a.client_id=f.user_id
left join
(select distinct customer_id as user_id, count(distinct symbol) as IPOs_applied
from ipo_data.ipo_application
where date(created_at)<=date(getdate()-2)
group by customer_id)g
on a.client_id=g.user_id
left join
(select user_id,ucc,sum(brokerage) as brokerage from analytics_team.user_wise_brokerage_daily
group by 1,2)h
on a.client_id=h.user_id
left join
(select client_id,
count(distinct exch_order_no) as total_etf_Orders,
sum(avg_traded_price*quantity) as total_etf_amount
from eq_summary.ORDER_SUMMARY where traded_qty > 0 and date(good_till_days_date)<=date(getdate()-2)
and upper(exch_instrument_type)='ETF'
group by client_id )b
on a.client_id=b.client_id
left join
(select user_id, total_payin_trxn,total_payin_amount,
(case when last_payin_month>=to_char(getdate()-90,'YYYY-MM') then 1 else 0 end) as Funds_added_last_3months from
(select
a.user_id, count(distinct payments_txn_id) as total_payin_trxn, sum(txn_amount) as total_payin_amount ,
max(to_char(created_at,'YYYY-MM')) as last_payin_month
from pm_payments.transaction_info a
where client_info_id=4
and payment_status='PAYMENT_SUCCESS' and date(created_at)<=date(getdate()-2)
group by user_id))c
on a.client_id=c.user_id
left join
(select client_id,sum(invested_amount) as invested_amount,sum(current_amount) as current_amount from
(select client_id, invested_amount, current_amount from
(select client_id,sum(qty*cost_price) as invested_amount,sum(qty*l1_ltp) as current_amount from
(select client_id, qty,cost_price, nse_scrip_code,nse_symbol,l1_load_date, l1_exchange,l1_scrip_code,l1_ltp from
(select client_id,qty,cost_price,nse_scrip_code ,nse_symbol from etl_jobs.rms_client_security_limit_history where
load_date =(select max(load_date) from etl_jobs.rms_client_security_limit_history) and cost_price > 0 and qty > 0 and nse_scrip_code!='NA')a
 left join
(select l1_load_date, l1_exchange,l1_scrip_code,l1_ltp from
(select l1_load_date, l1_exchange,l1_scrip_code,l1_ltp, rank() over (partition by l1_scrip_code order by l1_load_date desc) as row_num
from etl_jobs.eq_l1_watch_history
where l1_exchange ='NSE' and l1_load_date =(select max(l1_load_date) from etl_jobs.eq_l1_watch_history)
order by l1_scrip_code
)a
where row_num=1)b
on a.nse_scrip_code=l1_scrip_code)a
group by client_id)
union
(select client_id,sum(qty*cost_price) as invested_amount,sum(qty*l1_ltp) as current_amount
from
(select client_id, qty,cost_price, bse_scrip_code,l1_load_date, l1_exchange,l1_scrip_code,l1_ltp from
(select client_id,qty,cost_price,bse_scrip_code from etl_jobs.rms_client_security_limit_history where
load_date =(select max(load_date) from etl_jobs.rms_client_security_limit_history) and cost_price > 0 and qty > 0 and nse_scrip_code='NA')a
 left join
(select l1_load_date, l1_exchange,l1_scrip_code,l1_ltp from
(select l1_load_date, l1_exchange,l1_scrip_code,l1_ltp, rank() over (partition by l1_scrip_code order by l1_load_date desc) as row_num
from etl_jobs.eq_l1_watch_history
where l1_exchange ='BSE' and l1_load_date = (select max(l1_load_date) from etl_jobs.eq_l1_watch_history)
order by l1_scrip_code
)a
where row_num=1)b
on a.bse_scrip_code=l1_scrip_code)a
group by client_id) ) group by client_id )d
on a.client_id=d.client_id
left join
(select
customer_id as user_id,
count(distinct fms_txn_ref) as total_payout_trxn,
sum(amount) as total_payout_amount
from eq_fms.fms_txn a
where fms_txn_type='D'
and payment_status='S' and approval_status='A' and date(created_at)<=date(getdate() - 2)
group by user_id ) e
on a.client_id=e.user_id;
