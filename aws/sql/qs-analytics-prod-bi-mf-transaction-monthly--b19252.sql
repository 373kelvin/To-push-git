-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_transaction_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_transaction_monthly
-- fetched_at: 2026-06-30 04:18:46
--
-- Rerunnable refresh for analytics_gold.mf_transaction_monthly (transactional DELETE + INSERT).
-- Safe to re-run: on failure the transaction rolls back and old data is preserved.
-- Original one-time DDL was: create table analytics_gold.mf_transaction_monthly as <the select below>
begin;
delete from analytics_gold.mf_transaction_monthly;
insert into analytics_gold.mf_transaction_monthly
select 
date(to_char(transaction_date,'yyyy-mm-01') ) as month,
count(distinct case when pm_transaction_type in ('PURCHASE','NORMAL_REDEEM') then pm_user_id end) as Transacting_users,
count(distinct case when pm_transaction_type='PURCHASE' then pm_user_id end) as Investment_users,
count(distinct case when pm_investment_type='LUMPSUM' then pm_user_id end) as Lumpsum_users,
count(distinct case when pm_investment_type='SIP' and sip_frequency != 'DAILY' then pm_user_id end) as MSIP_users,
count(distinct case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is null then pm_user_id end) as Mreg_sip_users,
count(distinct case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is not null and pm_payment_method in ('PMANDATE','EMANDATE') then pm_user_id end) as Mtrans_xsip_users,
count(distinct case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is not null and pm_payment_method in ('UMANDATE') then pm_user_id end) as Mtrans_usip_users,
count(distinct case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is not null and (pm_payment_method not in ('PMANDATE','EMANDATE','UMANDATE') or pm_user_id is null) then pm_user_id end) as Mtrans_pgsip_users,
count(distinct case when pm_investment_type='SIP' and sip_frequency = 'DAILY' then pm_user_id end) as DSIP_users,
count(distinct case when pm_investment_type='SIP' and sip_frequency = 'DAILY' and bse_sip_date is null then pm_user_id end) as Dreg_sip_users,
count(distinct case when pm_investment_type='SIP' and sip_frequency = 'DAILY' and bse_sip_date is not null then pm_user_id end) as Dtrans_xsip_users,
count(distinct case when pm_transaction_type='NORMAL_REDEEM' then pm_user_id end) as Redemption_users,
count(distinct case when pm_transaction_type in ('PURCHASE','NORMAL_REDEEM') then pm_transaction_id end) as Transactions,
count(distinct case when pm_transaction_type='PURCHASE' then pm_transaction_id end) as Investments,
count(distinct case when pm_investment_type='LUMPSUM' then pm_transaction_id end) as Lumpsum,
count(distinct case when pm_investment_type='SIP' and sip_frequency != 'DAILY' then pm_transaction_id end) as MSIPs,
count(distinct case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is null then pm_transaction_id end) as Mreg_sip,
count(distinct case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is not null and pm_payment_method in ('PMANDATE','EMANDATE') then pm_transaction_id end) as Mtrans_xsip,
count(distinct case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is not null and pm_payment_method in ('UMANDATE') then pm_transaction_id end) as Mtrans_usip,
count(distinct case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is not null and (pm_payment_method not in ('PMANDATE','EMANDATE','UMANDATE') or pm_payment_method is null) then pm_transaction_id end) as Mtrans_pgsip,
count(distinct case when pm_investment_type='SIP' and sip_frequency = 'DAILY' then pm_transaction_id end) as DSIPs,
count(distinct case when pm_investment_type='SIP' and sip_frequency = 'DAILY' and bse_sip_date is null then pm_transaction_id end) as Dreg_sip,
count(distinct case when pm_investment_type='SIP' and sip_frequency = 'DAILY' and bse_sip_date is not null then pm_transaction_id end) as Dtrans_xsip,
count(distinct case when pm_transaction_type='NORMAL_REDEEM' then pm_transaction_id end) as Redemptions,
sum(case when pm_transaction_type in ('PURCHASE','NORMAL_REDEEM') then amount end) as ATransactions,
sum(case when pm_transaction_type='PURCHASE' then amount end) as AInvestments,
sum(case when pm_investment_type='LUMPSUM' then amount end) as ALumpsum,
sum(case when pm_investment_type='SIP' and sip_frequency != 'DAILY' then amount end) as AMSIPs,
sum(case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is null then amount end) as AMreg_sip,
sum(case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is not null and pm_payment_method in ('PMANDATE','EMANDATE') then amount end) as AMtrans_xsip,
sum(case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is not null and pm_payment_method in ('UMANDATE') then amount end) as AMtrans_usip,
sum(case when pm_investment_type='SIP' and sip_frequency != 'DAILY' and bse_sip_date is not null and (pm_payment_method not in ('PMANDATE','EMANDATE','UMANDATE') or pm_payment_method is null) then amount end) as AMtrans_pgsip,
sum(case when pm_investment_type='SIP' and sip_frequency = 'DAILY' then amount end) as ADSIPs,
sum(case when pm_investment_type='SIP' and sip_frequency = 'DAILY' and bse_sip_date is null then amount end) as ADreg_sip,
sum(case when pm_investment_type='SIP' and sip_frequency = 'DAILY' and bse_sip_date is not null  then amount end) as ADtrans_xsip,
sum(case when pm_transaction_type='NORMAL_REDEEM' then amount end) as ARedemptions,
GETDATE() + INTERVAL '5 hours 30 minutes' AS updated_at
from mf_transaction.mf_transaction 
where pm_transaction_status in ('SUCCESS','UPLOADED','AMOUNTCREDITED') 
and transaction_date >= '2025-01-01'
and pm_transaction_id not like 'E%'
group by 1;
commit;
select count(*) as rows_loaded, max(updated_at) as updated_at from analytics_gold.mf_transaction_monthly;
