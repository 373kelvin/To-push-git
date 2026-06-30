-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics_gold.mf_amc_since_2025
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics_gold.mf_amc_since_2025
-- fetched_at: 2026-06-30 04:56:08
--
-- 2-MONTH INCREMENTAL refresh (current + previous month).
-- Older months are preserved; only the last 2 months are deleted & rebuilt each run.
-- Cutoff = first day of previous month (IST). months column = first-of-month date.
begin;

delete from analytics_gold.mf_amc_since_2025
where months >= date_trunc('month', add_months(getdate() + interval '5 hours 30 minutes', -1))::date;

insert into analytics_gold.mf_amc_since_2025

select 
date(to_char(transaction_date,'yyyy-mm-01')) as months,
isnull(pm_amc_code, 'NA') as pm_amc_code,
count(distinct case when pm_transaction_type in ('PURCHASE','NORMAL_REDEEM') then pm_user_id end) as Transacting_users,
count(distinct case when pm_transaction_type='PURCHASE' then pm_user_id end) as Investment_users,
count(distinct case when pm_investment_type='LUMPSUM' then pm_user_id end) as Lumpsum_users,
count(distinct case when pm_investment_type='SIP' then pm_user_id end) as SIP_users,
count(distinct case when pm_investment_type='SIP' and bse_sip_date is null then pm_user_id end) as reg_sip_users,
count(distinct case when pm_investment_type='SIP' and bse_sip_date is not null and pm_payment_method in ('PMANDATE','EMANDATE') then pm_user_id end) as trans_xsip_users,
count(distinct case when pm_investment_type='SIP' and bse_sip_date is not null and (pm_payment_method not in ('PMANDATE','EMANDATE') or pm_user_id is null) then pm_user_id end) as trans_pgsip_users,
count(distinct case when pm_transaction_type='NORMAL_REDEEM' then pm_user_id end) as Redemption_users,
count(distinct case when pm_transaction_type in ('PURCHASE','NORMAL_REDEEM') then pm_transaction_id end) as Transactions,
count(distinct case when pm_transaction_type='PURCHASE' then pm_transaction_id end) as Investments,
count(distinct case when pm_investment_type='LUMPSUM' then pm_transaction_id end) as Lumpsum,
count(distinct case when pm_investment_type='SIP' then pm_transaction_id end) as SIPs,
count(distinct case when pm_investment_type='SIP' and bse_sip_date is null then pm_transaction_id end) as reg_sip,
count(distinct case when pm_investment_type='SIP' and bse_sip_date is not null and pm_payment_method in ('PMANDATE','EMANDATE') then pm_transaction_id end) as trans_xsip,
count(distinct case when pm_investment_type='SIP' and bse_sip_date is not null and (pm_payment_method not in ('PMANDATE','EMANDATE') or pm_payment_method is null) then pm_transaction_id end) as trans_pgsip,
count(distinct case when pm_transaction_type='NORMAL_REDEEM' then pm_transaction_id end) as Redemptions,
sum(case when pm_transaction_type in ('PURCHASE','NORMAL_REDEEM') then amount end) as ATransactions,
sum(case when pm_transaction_type='PURCHASE' then amount end) as AInvestments,
sum(case when pm_investment_type='LUMPSUM' then amount end) as ALumpsum,
sum(case when pm_investment_type='SIP' then amount end) as ASIPs,
sum(case when pm_investment_type='SIP' and bse_sip_date is null then amount end) as Areg_sip,
sum(case when pm_investment_type='SIP' and bse_sip_date is not null and pm_payment_method in ('PMANDATE','EMANDATE') then amount end) as Atrans_xsip,
sum(case when pm_investment_type='SIP' and bse_sip_date is not null and (pm_payment_method not in ('PMANDATE','EMANDATE') or pm_payment_method is null) then amount end) as Atrans_pgsip,
sum(case when pm_transaction_type='NORMAL_REDEEM' then amount end) as ARedemptions,
GETDATE() + INTERVAL '5 hours 30 minutes' AS updated_at
from     mf_transaction.mf_transaction 
where    pm_transaction_status in ('SUCCESS','AMOUNTCREDITED') 
and      transaction_date      >=  date_trunc('month', add_months(getdate() + interval '5 hours 30 minutes', -1))::date
group by 1, 2;
commit;
select count(*) as rows_loaded, max(updated_at) as updated_at from analytics_gold.mf_amc_since_2025;
