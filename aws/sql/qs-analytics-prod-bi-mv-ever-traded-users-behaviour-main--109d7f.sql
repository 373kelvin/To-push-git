-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mv_ever_traded_users_behaviour_main
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mv_ever_traded_users_behaviour_main
-- fetched_at: 2026-06-30 04:19:38
--
truncate table analytics_team.mv_ever_traded_user_behaviour_v1_main_orders;

insert into analytics_team.mv_ever_traded_user_behaviour_v1_Main_orders
(with base as 
(select distinct client_id as user_id,
count(distinct exch_order_no) as ttl_orders, 
count(distinct case when  segment='D' then exch_order_no end) as fo_orders,
count(distinct case when segment='E' then exch_order_no end) as eq_orders,
count(distinct case when Product_name='MTF' then  exch_order_no end) as mtf_orders,
count(distinct case when upper(exch_instrument_type)='ETF' then  exch_order_no end) as etf_orders,
count(distinct case when to_char(add_months(getdate(),-1),'yyyy-mm')=to_char(date(good_till_days_date),'yyyy-mm') and Segment='E' then exch_order_no end) as LM_eq_orders,
count(distinct case when to_char(getdate(),'yyyy-mm')=to_char(date(good_till_days_date),'yyyy-mm') and Segment='E' then exch_order_no end) as CM_eq_orders,
count(distinct case when to_char(add_months(getdate(),-1),'yyyy-mm')=to_char(date(good_till_days_date),'yyyy-mm') and Segment='D' then exch_order_no end) as fo_eq_orders,
count(distinct case when to_char(getdate(),'yyyy-mm')=to_char(date(good_till_days_date),'yyyy-mm') and Segment='D' then exch_order_no end) as CM_fo_orders,
max(date(good_till_days_date)) as ltd,
min(date(good_till_days_date)) as ftd,
max(date(case when segment='E' then good_till_days_date end)) as eq_ltd,
min(date(case when segment='E' then good_till_days_date end)) as eq_ftd,
max(date(case when segment='D' then good_till_days_date end)) as fo_ltd,
min(date(case when segment='D' then good_till_days_date end)) as fo_ftd,
max(date(case when Product_name='MTF' then good_till_days_date end)) as mtf_ltd,
min(date(case when Product_name='MTF' then good_till_days_date end)) as mtf_ftd,
count(case when lower(platform_name) not like 'paytm%' and lower(platform_name) not like 'web%' then exch_order_no end) as main_orders





from eq_summary.order_summary
where traded_qty>0
group by 1
),

stock_sips_cte as 
(select a.user_id,symbol_name as new_sip_td from 
(select * from
(select distinct client_id as user_id,paytm_scrip_id,created_at,rnk,
row_number() over(partition by client_id order by created_at desc) as lts
from
(select sip_id,client_id, paytm_scrip_id, frequency, sip_day, sip_date, invest_type, created_at,
row_number() over(partition by client_id, paytm_scrip_id order by created_at asc ) as rnk
from  eq_fo.sip_instruction)
where rnk=1 and date(created_at)=date(getdate())
) 
where lts=1) a
left join
(select distinct id, symbol_name from 
(select id, symbol_name from  bodatadb.equity_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.etf_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.reit_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.invit_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.bond_scrip_master)
) c
on a.paytm_scrip_id=c.id),



upi_mandate_cte as 
(select distinct user_id from 
(
        SELECT distinct user_id,status,  row_number() over(partition by user_id order by created_at desc) as rnk
        FROM pm_mandates.mandate_entity 
        WHERE client_origin = 22 
          AND mandate_sub_type = 'UPI'
          AND is_delete = 0 
          AND bank_id IS NOT NULL
    )
where rnk=1 and status='SUCCESS'
),

sip_failed_today_cte as 
(select distinct eq_client_id as user_id from 
(select eq_client_id,EQ_REMARKS2,eq_reason_description,eq_good_till_date,eq_ord_status,eq_order_no,
ROW_NUMBER() OVER(partition by eq_order_no order by eq_serial_no DESC) as rnk from eq_mo_oms.eq_orders )
where EQ_REMARKS2 LIKE '%$SP$%'  
and  eq_reason_description like '%Margin Exceeds%' and date(eq_good_till_date)=date(getdate()) and eq_ord_status='R' and rnk=1),



platform_cte as
(select user_id,
        (case 
                when active <> 1 then 0
                when active = 1 then 1
        end) as platform from
(select user_id,active, row_number() over(partition by user_id order by updated_at desc) as rnk  from mf_communication.communication_user_device_mapping)
where rnk=1
),

visited_cte as 
(select distinct user_id,visited_date,last_visited_platform, main_visited_days from 
(select distinct user_id, visited_date, last_visited_platform, row_number() over(partition by user_id order by visited_date desc) as rnk,
sum(case when last_visited_platform=1 then 1 else 0 end) over(partition by user_id) as main_visited_days
from
(select * from 
(select distinct user_id,date(created_at) as visited_date,
(case when platform in('paytm-android','paytm-ios') then 0 else 1 end) as last_visited_platform


from pf_analytics.user_activity_track )
union all
(select distinct user_id,date(created_at) as visited_date,
(case when platform in('paytm-android','paytm-ios') then 0 else 1 end) as last_visited_platform

from pf_analytics.user_activity_track_back_up)
))
where rnk=1),

names_cte as
(select user_id,
        enc_first_name,
        enc_last_name
from mf_kyc.kyc_user_details),

aum_cte as 
 (select distinct user_id, total_aum,total_invested,pnl as aum_pnl from analytics_team.rms_client_security_limit_2 where doubtful=0),

ledger_balance_cte as 
(select distinct cast(user_id as varchar) user_id,equity_ucc,cast(vdt_running_bal as bigint) as ledger from 
(select ucc,vdt_running_bal,row_number() over(partition by ucc order by voucher_date desc, sno desc) as rnk from dbo.ledger_staging_new
) m
join
(select user_id,equity_ucc from mf_paytmmoney.user_onboarding_details
--where user_id in('2826620','20866904','287573989','8545026','253619393','1383152426','1324327538')
) n
on m.ucc=n.equity_ucc
where rnk=1),

ebu_base as
(
select distinct client_id as user_id
     , 
     (case when to_char(ftd, 'yyyy-mm') = to_char(add_months(getdate() ,-1),'yyyy-mm') then 'm1'
            when to_char(ftd, 'yyyy-mm') = to_char(add_months(getdate() ,-2),'yyyy-mm') then 'm2'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() ,-1),'yyyy-mm') then 'repeat'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() ,-2),'yyyy-mm') then 'react_m2'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() ,-3),'yyyy-mm') then 'react_m3'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() ,-4),'yyyy-mm') then 'react_m4'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() , -5),'yyyy-mm') then 'react_m5'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() , -6),'yyyy-mm') then 'react_m6'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() , -7),'yyyy-mm') then 'react_m7'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() , -8),'yyyy-mm') then 'react_m8'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() , -9),'yyyy-mm') then 'react_m9'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() ,-10),'yyyy-mm') then 'react_m10'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() ,-11),'yyyy-mm') then 'react_m11'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(getdate() ,-12),'yyyy-mm') then 'react_m12'
            when to_char(ltd, 'yyyy-mm') < to_char(add_months(getdate() ,-12),'yyyy-mm') then 'dormant'
            end) as old_stage,

(case when to_char(ftd, 'yyyy-mm') = to_char(add_months(date(getdate()) ,-1),'yyyy-mm') then 'M1' 
            when  to_char(ftd, 'yyyy-mm') = to_char(add_months(date(getdate()) ,-2),'yyyy-mm') then 'M2'
            when  to_char(ftd, 'yyyy-mm') = to_char(add_months(date(getdate()) ,-3),'yyyy-mm') then 'M3'
            when to_char(ltd, 'yyyy-mm') = to_char(add_months(date(getdate()) ,-1),'yyyy-mm') then 'repeat'
            when to_char(ltd, 'yyyy-mm') <= to_char(add_months(date(getdate()) ,-2),'yyyy-mm') 
            and to_char(ltd, 'yyyy-mm') >= to_char(add_months(date(getdate()) ,-12),'yyyy-mm') then 'Business_react'
            when to_char(ltd, 'yyyy-mm') < to_char(add_months(date(getdate()) ,-12),'yyyy-mm') then 'Dormant' end) as new_user_type

from   (
select   client_id::varchar as client_id
      , min(date(good_till_days_date)) as ftd
      , max(date(good_till_days_date)) as ltd
from     eq_summary.ORDER_SUMMARY 
where    traded_qty > 0 and  client_id::varchar not in(select user_id::varchar from analytics_team.internal_users)
and      date(good_till_days_date) < date(to_char(add_months(current_date,  0), 'yyyy-mm-01'))
group by 1
)

),


active_sip_cte as 
(select user_id,active_sips,symbol_name as lst_active_sip from 
(select client_id as user_id,active_sips, paytm_scrip_id from 
(select client_id, 
row_number() over(partition by client_id order by created_at desc) as rnk,
count(sip_id) over(partition by client_id) as active_sips,
paytm_scrip_id
from eq_fo.sip_instruction
where status='ACTIVE')
where rnk=1) a

left join
(select distinct id, symbol_name from 
(select id, symbol_name from  bodatadb.equity_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.etf_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.reit_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.invit_scrip_master)
union all
(select distinct id, symbol_name from bodatadb.bond_scrip_master)
) b
on a.paytm_scrip_id=b.id)

select * from 
(select a.user_id, new_sip_td, 
ttl_orders,
fo_orders,
eq_orders,
mtf_orders,
etf_orders,
LM_eq_orders,
CM_eq_orders,
fo_eq_orders,
CM_fo_orders,
ltd,
ftd,
eq_ltd,
eq_ftd,
fo_ltd,
fo_ftd,
mtf_ltd,
mtf_ftd,
total_aum,
total_invested,
aum_pnl,
(case when c.user_id is not null then 1 else 0 end) as upi_mandate,
(case when d.user_id is not null then 1 else 0 end) as sip_failed_td,
platform,
visited_date as last_visited_date,
last_visited_platform,
main_visited_days,
enc_first_name,
enc_last_name,
ledger,
old_stage,
new_user_type,
active_sips,
lst_active_sip,
main_orders


from base a
left join stock_sips_cte        b on a.user_id=b.user_id 
left join upi_mandate_cte       c on a.user_id=c.user_id
left join sip_failed_today_cte  d on a.user_id=d.user_id
left join platform_cte          e on a.user_id=e.user_id
left join visited_cte           f on a.user_id=f.user_id
left join names_cte             g on a.user_id=g.user_id
left join aum_cte               h on a.user_id=h.user_id
left join ledger_balance_cte    i on a.user_id=i.user_id
left join ebu_base              j on a.user_id=j.user_id
left join active_sip_cte        k on a.user_id=k.user_id))
