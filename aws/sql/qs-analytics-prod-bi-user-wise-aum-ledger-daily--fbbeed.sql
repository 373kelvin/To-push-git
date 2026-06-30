-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_wise_aum_ledger_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_wise_aum_ledger_daily
-- fetched_at: 2026-06-30 04:29:09
--
insert into analytics_team.user_wise_aum_ledger_daily

-- select * from user_wise_aum_ledger_daily limit 1000
-- limit 90
with cte_ir as (
select distinct user_id::varchar as user_id
from   mf_paytmmoney.ir_users
where  readiness_date is not null
--  and    user_id in (22826855, 1713781803, 270669836, 11519122)
),


cte_sgb_aum as (
select   client_id::varchar    as user_id
      , sum(qty * previous_close) as aum_sgb
from     eq_oms.rms_client_security_limit
where    isin_code in (select distinct isin from analytics_team.sgb_isin)
group by 1
having aum_sgb>0
),



cte_eq_aum as (
select   client_id::varchar    as user_id
       , sum(qty * previous_close) as aum_eq
from     eq_oms.rms_client_security_limit
where    isin_code not in (select distinct  isin from analytics_team.sgb_isin)
       and isin_code not in (select distinct isin from analytics_team.etf_isin)
group by 1
having aum_eq>0
),

cte_mf_aum as (
select   user_id::varchar                 as user_id
       , sum(total_allocated_units * nav) as aum_mf
from    ( select  isin
                , user_id
                , total_allocated_units
                , total_invested_amount 
          from    mf_portfolio.portfolio_schemeview 
          where   total_allocated_units > 0           ) as a 
                                                        left join 
        mf_portfolio.portfolio_latest_nav_info          as b 
                                                        on a.isin = b.isin 
group by 1
having aum_mf>0
),

cte_nps_aum as (
select   user_id::varchar as user_id
       , sum(total_current_value) as aum_nps
from     nps_portfolio.nps_schemeview
group by 1
having aum_nps>0
),

cte_etf_aum as (
select   client_id::varchar    as user_id
       , sum(qty * previous_close) as aum_etf
from     eq_oms.rms_client_security_limit
where    isin_code in (select distinct isin from analytics_team.etf_isin)
group by 1
having aum_etf>0
),


cte_bonds_aum as (
select   client_id::varchar    as user_id
       , sum(qty * previous_close) as aum_bonds
from     eq_oms.rms_client_security_limit
where    isin_code in (select  distinct isin from analytics_team.bonds_isin)
group by 1
having aum_bonds>0
),


cte_ledger as (
select user_id::varchar as user_id, cast(vdt_running_bal as bigint) as ledger_balance
from  ( select ucc, vdt_running_bal, row_number() over(partition by ucc order by sno desc) as rnk
        from   dbo.ledger_staging_new                ) as m
                                                       join
      ( select user_id, equity_ucc
        from   mf_paytmmoney.user_onboarding_details ) as n
                                                       on m.ucc = n.equity_ucc
where rnk = 1
),

-- drop table user_wise_aum_ledger_daily
-- create table user_wise_aum_ledger_daily(user_id  bigint, dates  date, aum_eq  bigint, aum_sgb  bigint, 
-- aum_etf  bigint, aum_bonds  bigint,aum_mf bigint, aum_nps  bigint, total_aum  bigint, ledger_balance  bigint
-- )

-- insert into analytics_team.user_wise_aum_ledger_daily

final as

(select cte_ir.user_id::bigint as user_id,
        date(getdate())-1 as dates, 
        aum_eq, aum_sgb,aum_etf, aum_bonds,  aum_mf, aum_nps,
       isnull(aum_eq,0) + isnull(aum_sgb,0) + isnull(aum_etf,0) + isnull(aum_bonds,0) + isnull(aum_mf,0) + isnull(aum_nps,0) as total_aum,
       ledger_balance
       from cte_ir 
       left join cte_sgb_aum on cte_ir.user_id = cte_sgb_aum.user_id
       left join cte_eq_aum on cte_ir.user_id = cte_eq_aum.user_id
       left join cte_mf_aum on cte_ir.user_id = cte_mf_aum.user_id
       left join cte_nps_aum on cte_ir.user_id = cte_nps_aum.user_id
       left join cte_etf_aum on cte_ir.user_id = cte_etf_aum.user_id
       left join cte_bonds_aum on cte_ir.user_id = cte_bonds_aum.user_id
       left join cte_ledger on cte_ir.user_id = cte_ledger.user_id
       )
       
-- insert into analytics_team.user_wise_aum_ledger_daily
-- show table user_wise_aum_ledger_daily
(select * from final
where total_aum>0 or ledger_balance>0);
