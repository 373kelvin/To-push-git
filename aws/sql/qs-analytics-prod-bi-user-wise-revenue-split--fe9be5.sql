-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_wise_revenue_split
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_wise_revenue_split
-- fetched_at: 2026-06-30 04:30:53
--
truncate table analytics_team.user_wise_revenue_split;

insert into analytics_team.user_wise_revenue_split select A.user_id, A.ucc,case when C.cash_brokerage is null then 0 else C.cash_brokerage end as cash_brokerage,
(case when D.FO_brokerage is null then 0 else D.FO_brokerage end) as FO_brokerage,
B.Depository_Charges,A.Other_charges ,
case when Subscription_Charges is null then 0 else Subscription_Charges end as Subscription_Charges ,
case when PG_Charges is null then 0 else PG_Charges end as PG_Charges,
((case when C.cash_brokerage is null then 0 else C.cash_brokerage end)+
 (case when D.FO_brokerage is null then 0 else D.FO_brokerage end) + B.Depository_Charges+A.Other_charges
 +(case when Subscription_Charges is null then 0 else Subscription_Charges end)+
(case when PG_Charges is null then 0 else PG_Charges end) ) as Total
from
(select a.user_id,equity_ucc as ucc,
case when other_charges is null then 0 else other_charges end as other_charges from
(select user_id,equity_ucc from mf_paytmmoney.user_onboarding_details
group by 1,2)a
left join
(select ucc,sum(Other_Charges) as Other_Charges from
(select ucc,
SUM(case when jv_type in ('CALLTRADE','PHYSICALDOCUMENT','DPC') then amount else 0 end) as Other_Charges
from dbo.VW_cls_client_ledger where voucher_type='Journal Voucher' group by 1
UNION
select ucc,sum(delayed_payment_charges) as Other_Charges
from dbo.vw_client_accrual group by 1)
group by 1)b
on a.equity_ucc=b.ucc) A
LEFT JOIN
(select ucc,sum(charges) as Depository_Charges from
(select ucc,SUM(external_dp_charges) as charges
from dbo.vw_client_accrual group by 1
union
select ucc,SUM(case when jv_type in ('EXTERNALDP','INTERNALDP') then amount else 0 end) as charges
from dbo.vw_cls_client_ledger where voucher_type='Journal Voucher'
group by 1) group by 1) B
ON A.ucc = B.ucc
LEFT JOIN
(select ucc,sum(BROKERAGE) as cash_brokerage from dbo.vw_cls_trade
group by 1) C
ON A.ucc=C.ucc
left join
(select ucc,sum(BROKERAGE) as FO_brokerage from dbo.vw_cls_trade_fno
group by 1) D
ON A.ucc=D.ucc
left join
(select ucc,
SUM(case when jv_type in ('SUBSCRIPTION','SUBSCRIP') then amount else 0 end) as Subscription_Charges
from dbo.VW_cls_client_ledger where voucher_type='Journal Voucher' group by 1)e
on a.ucc=e.ucc
left join
(select ucc,
SUM(case when jv_type in ('PG') then amount else 0 end) as PG_Charges
from dbo.VW_cls_client_ledger where voucher_type='Journal Voucher' group by 1)f
on a.ucc=f.ucc
order by 1 desc
