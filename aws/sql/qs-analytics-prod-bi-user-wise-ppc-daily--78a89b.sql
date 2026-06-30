-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_wise_ppc_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_wise_ppc_daily
-- fetched_at: 2026-06-30 04:30:47
--
-- create or replace view user_ppc_daily_vw as

insert into analytics_team.user_wise_ppc_daily

with cte_ir as (
select distinct user_id::varchar as user_id
from   mf_paytmmoney.ir_users
where  readiness_date::date <= date(getdate())-1
),

cte_fo as (
select distinct client_id::varchar as user_id
from   eq_summary.order_summary
where  traded_qty >  0
and    segment    = 'D'
and    upper(exch_instrument_type) <> 'ETF'
and    good_till_days_date::date <= date(getdate())-1
),

cte_eq as (
select distinct user_id
from  analytics_team.user_wise_aum_ledger_daily where date(dates)=date(getdate())-1 and aum_eq>0
),

cte_mtf as (
select distinct client_id::varchar as user_id
from   eq_summary.order_summary
where  traded_qty > 0
and    upper(product_name) = 'MTF'
and    good_till_days_date::date <= date(getdate())-1

union

select distinct client_id
from   eq_fo_margin_pledge.pledge_request
where  internal_status = 7
and    trading_date::date <= date(getdate())-1
),

cte_ipo as (
select distinct customer_id::varchar as user_id
from   ipo_data.ipo_application
where  created_at::date <= date(getdate())-1
and    application_status in ('PAYMENT_SUCCESS','ALLOTMENT_SUCCESSFUL','ALLOTMENT_FAILED')
),

cte_eq_sip as (
select distinct client_id::varchar as user_id
from   (select distinct client_id, platform, sip_id
        from   eq_fo.sip_instruction
        where  upper(status) = 'ACTIVE'             ) as a
                                                      join
       (select sip_id, order_id, order_date
        from   eq_fo.sip_order
        where  order_creation_status ='SUCCESS'
        and    order_date::date <= date(getdate())-1     ) as b
                                                      on a.sip_id = b.sip_id
),

cte_mf as (
select distinct user_id
from   (
select   user_id::varchar                 as user_id
       from analytics_team.user_wise_aum_ledger_daily where date(dates)=date(getdate())-1 and  aum_mf > 0 )
),

cte_etf as (
select  distinct  user_id::varchar        as user_id
from     analytics_team.user_wise_aum_ledger_daily
where    date(dates)=date(getdate())-1 and  aum_etf > 0 ),



cte_bonds as 
(select distinct client_id::varchar as user_id 
from   eq_summary.order_summary
where  traded_qty>0 
and    good_till_days_date::date <= date(getdate())-1
and    isin in (select isin from analytics_team.bonds_isin)),

cte_nps as 

(select  distinct a.user_id::varchar as user_id
from     nps_transaction.nps_master_transaction as a
                                                left join
         nps_transaction.nps_payments           as b
                                                on a.order_id=b.order_id
where    transaction_status in ('INITIATED','SUCCESS','UPLOADED')
and      payment_status ='PAYMENTDONE'
and      a.created_at::date <= date(getdate())-1),


cte_ncd as 

(
select    customer_id::varchar as user_id
from     debt_ipo.debt_ipo_applications
where    application_status in ('PAYMENT_SUCCESS','ALLOTMENT_SUCCESSFUL','ALLOTMENT_FAILED')
and      created_at::date <= date(getdate())-1
),





final_ppc as (
select cte_ir.user_id
     , case when cte_eq.user_id     is not null then 1 else 0 end as eq
     , case when cte_fo.user_id     is not null then 1 else 0 end as fo
     , case when cte_mf.user_id     is not null then 1 else 0 end as mf
     , case when cte_mtf.user_id    is not null then 1 else 0 end as mtf
     , case when cte_ipo.user_id    is not null then 1 else 0 end as ipo
     , case when cte_etf.user_id    is not null then 1 else 0 end as etf
     , case when cte_eq_sip.user_id is not null then 1 else 0 end as eq_sip,
     (case when cte_bonds.user_id is not null then 1 else 0 end) as bonds,
(case when cte_nps.user_id is not null then 1 else 0 end) as nps,
(case when cte_ncd.user_id is not null then 1 else 0 end) as ncd,


eq+fo+mf+mtf+ipo+etf+eq_sip+bonds+nps+ncd as total_product

from      cte_ir
left join cte_fo     on cte_ir.user_id = cte_fo.user_id
left join cte_mtf    on cte_ir.user_id = cte_mtf.user_id
left join cte_eq     on cte_ir.user_id = cte_eq.user_id
left join cte_ipo    on cte_ir.user_id = cte_ipo.user_id
left join cte_eq_sip on cte_ir.user_id = cte_eq_sip.user_id
left join cte_mf     on cte_ir.user_id = cte_mf.user_id
left join cte_etf    on cte_ir.user_id = cte_etf.user_id
left join cte_bonds    on cte_ir.user_id = cte_bonds.user_id
left join cte_nps    on cte_ir.user_id = cte_nps.user_id
left join cte_ncd    on cte_ir.user_id = cte_ncd.user_id

)
 
(select  distinct user_id::bigint,
         total_product::integer, 
         date(getdate())-1 as created_at
from final_ppc where total_product > 0);
