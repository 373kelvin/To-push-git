-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-m0_dod_open_funnel
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-m0_dod_open_funnel
-- fetched_at: 2026-06-30 04:15:13
--
truncate table analytics_team.m0_dod_open_funnel;

insert into analytics_team.m0_dod_open_funnel
with ir_base as (
select user_id::varchar as user_id, readiness_date::date as ir_date
from   mf_paytmmoney.ir_users
where  financial_product = 'EQUITY'
and    sub_product = 'CASH'
and    readiness_date is not null
union all
select null, '2025-04-20' as ir_date
),

platform_info as (
select distinct user_id::varchar as user_id
     , platform
     , case when platform in ('paytm-android','paytm-ios') then 'Mini' else 'Main' end as esign_platform
from   analytics_team.ir_user_platform_info
),

channel_info as (
select distinct user_id::varchar as user_id, channel
from   analytics_team.user_level_channel_new_attribution
),

fund_add_success as (
select  customer_id, payment_status, platform, payment_type
      , case when platform in ('paytm-android','paytm-ios') then 'Mini' else 'Main' end as platform_name
      , created_at::date as funds_add_date
      , to_char(funds_add_date, 'yyyy-mm') as mnth
      , row_number() over (partition by customer_id order by created_at) as rn
from    eq_fms.fms_txn
where   fms_txn_type   = 'C'
and     payment_status = 'S'
-- and     customer_id in (select user_id from ir_base)
qualify rn = 1
),

first_trade_trans as (
select  client_id
      , good_till_days_date::date as traded_dt
      , to_char(traded_dt, 'yyyy-mm') as mnth
      , case when platform_name in ('paytm-android','paytm-ios') then 'Mini' else 'Main' end as platform_name
      , row_number() over (partition by client_id order by good_till_days_date) as rn
from    eq_summary.order_summary
where   traded_qty >  0
and     status     = 'Traded'
-- and      client_id in (select user_id from ir_base)
qualify rn = 1
),

fund_add_all_trans as (
select  customer_id, payment_status, platform, payment_type
      , case when platform in ('paytm-android','paytm-ios') then 'Mini' else 'Main' end as platform_name
      , created_at::date as funds_add_date
      , to_char(funds_add_date, 'yyyy-mm') as mnth
      , row_number() over (partition by customer_id order by created_at) as rn
from    eq_fms.fms_txn
where   fms_txn_type   = 'C'
qualify rn = 1
),

user_base as (
select  a.user_id
      , a.ir_date
      , isnull(channel, 'Organic') as channel
      , isnull(esign_platform, 'Main') as esign_platform
      , d.platform_name as fund_add_platform
      , e.platform_name as first_trade_platform
      , case when  esign_platform = 'Mini' and (fund_add_platform = 'Main' or first_trade_platform = 'Main') then 'Yes' else 'No' end as upgrade_flag
 --   , case when (esign_platform = 'Mini' and (fund_add_platform = 'Main' or first_trade_platform = 'Main'))
 --             or esign_platform = 'Main'                                                                   then 'Yes' else 'No' end as upgrade_flag
from     ir_base           as  a
                           left join
         platform_info     as  b
                           on  a.user_id = b.user_id
                           left join
         channel_info      as  c
                           on  a.user_id = c.user_id
                           left join
         fund_add_success  as  d
                           on  a.user_id = d.customer_id
                           left join
         first_trade_trans as  e
                           on  a.user_id = e.client_id
),

visits_base as (

select  b.*, c.channel, a.upgrade_flag
from    user_base as a
                  inner join
(
select  created_at::date as created_at
      , to_char(created_at::date, 'yyyy-mm') as mnth
      , user_id
      , JSON_EXTRACT_PATH_TEXT(enc_x_user_agent, 'platform') as platform
      , case when platform in ('paytm-android','paytm-ios') then 'Mini' else 'Main' end as platform_name
from    pf_analytics.user_activity_track
where   created_at::date >= '2024-09-01'
) as b
  on  a.user_id     = b.user_id
  and b.created_at >= a.ir_date
  left join
  channel_info as c
  on  a.user_id = c.user_id

),

base_ir as (
select *
from 
(
select  a.ir_date, a.channel, a.esign_platform, a.upgrade_flag, isnull(count(distinct b.user_id), 0) as ir_users
      , sum(ir_users) over (partition by a.channel, a.esign_platform, a.upgrade_flag order by a.ir_date ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) as ir_users_cumm
from    (
select   ir_date, channel, esign_platform, upgrade_flag
from   ( select  distinct ir_date        from user_base) as a cross join
       ( select  distinct channel        from user_base) as b cross join
       ( select  distinct esign_platform from user_base) as c cross join
       ( select  distinct upgrade_flag   from user_base) as d
) as a
  left join
  user_base as b
  on  a.ir_date = b.ir_date
  and a.channel = b.channel
  and a.esign_platform = b.esign_platform
  and a.upgrade_flag = b.upgrade_flag
group by 1, 2, 3, 4
)  as base
),

base_visit as (
select   created_at, isnull(channel, 'NA') as channel, platform_name, upgrade_flag, count(distinct user_id) as mau
from     visits_base
group by 1, 2, 3, 4
),

base_funds as (
select coalesce(a.funds_add_date, b.funds_add_date) as funds_add_date
     , coalesce(a.channel, b.channel) as channel
     , coalesce(a.platform_name, b.platform_name) as platform_name
     , coalesce(a.upgrade_flag, b.upgrade_flag) as upgrade_flag
     , isnull(funds_initiated, 0) as funds_initiated
     , isnull(funds_added, 0) as funds_added
from   (
select   a.funds_add_date, channel, platform_name, upgrade_flag, count(distinct a.customer_id) as funds_initiated
from   ( select  *
         from    fund_add_all_trans
         where   funds_add_date >= '2024-09-01' ) as a
                                                  left join
       user_base                                  as c
                                                  on a.customer_id = c.user_id
group by 1, 2, 3, 4
) as  a
  full outer join
(
select   a.funds_add_date, channel, platform_name, upgrade_flag, count(distinct a.customer_id) as funds_added
from   ( select  *
         from    fund_add_success
         where   funds_add_date >= '2024-09-01' ) as a
                                                  left join
       user_base                                  as c
                                                  on a.customer_id = c.user_id
group by 1, 2, 3, 4
) as  b
  on  a.funds_add_date = b.funds_add_date
  and a.channel        = b.channel
  and a.platform_name  = b.platform_name
  and a.upgrade_flag   = b.upgrade_flag
),

base_trade as (
select   a.traded_dt, channel, platform_name, upgrade_flag, count(distinct a.client_id) as first_traded
from   ( select  *
         from    first_trade_trans
         where   traded_dt       >= '2024-09-01' ) as a
                                                  left join
       user_base                                  as c
                                                  on a.client_id = c.user_id
group by 1, 2, 3, 4
)

select   a.*, b.mau, c.funds_initiated, c.funds_added, d.first_traded
from     base_ir    as  a
                    left join
         base_visit as  b
                    on  a.ir_date        = b.created_at
                    and a.channel        = b.channel
                    and a.esign_platform = b.platform_name
                    and a.upgrade_flag   = b.upgrade_flag
                    left join
         base_funds as  c
                    on  a.ir_date        = c.funds_add_date
                    and a.channel        = c.channel
                    and a.esign_platform = c.platform_name
                    and a.upgrade_flag   = c.upgrade_flag
                    left join
         base_trade as  d
                    on  a.ir_date        = d.traded_dt
                    and a.channel        = d.channel
                    and a.esign_platform = d.platform_name
                    and a.upgrade_flag   = d.upgrade_flag
where    a.ir_date  >= '2024-09-01'
order by 1 desc, 3, 2, 4;
