-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-m0_dod_closed_funnel
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-m0_dod_closed_funnel
-- fetched_at: 2026-06-30 04:15:07
--
truncate table analytics_team.m0_dod_closed_funnel;

insert into analytics_team.m0_dod_closed_funnel
with ir_base as (
select user_id::varchar as user_id, readiness_date::date as ir_date, to_char(ir_date, 'yyyy-mm') as mnth
from   mf_paytmmoney.ir_users
where  financial_product = 'EQUITY'
and    sub_product = 'CASH'
and    readiness_date::date >= '2024-09-01'
),

channel_info as (
select distinct user_id::varchar as user_id, channel
from   analytics_team.user_level_channel_new_attribution
),

platform_info as (
select distinct user_id::varchar as user_id
     , platform
     , case when platform in ('paytm-android','paytm-ios') then 'Mini' else 'Main' end as esign_platform
from   analytics_team.ir_user_platform_info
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
and     customer_id in (select user_id from ir_base)
qualify rn = 1
),

first_trade_trans as (
select   client_id
      , good_till_days_date::date as traded_dt
      , to_char(traded_dt, 'yyyy-mm') as mnth
      , case when platform_name in ('paytm-android','paytm-ios') then 'Mini' else 'Main' end as platform_name
      , row_number() over (partition by client_id order by good_till_days_date) as rn
from     eq_summary.order_summary
where    traded_qty >  0
and      status     = 'Traded'
and      client_id in (select user_id from ir_base)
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
and     customer_id in (select user_id from ir_base)
qualify rn = 1
),

visits_base as (
select   a.user_id, b.created_at, b.mnth, b.platform_name, row_number() over (partition by a.user_id order by b.created_at) as rn
from    ir_base as a
          left join
        (select  created_at::date as created_at
               , to_char(created_at::date, 'yyyy-mm') as mnth
               , user_id::varchar as user_id
               , JSON_EXTRACT_PATH_TEXT(enc_x_user_agent, 'platform') as platform
               , case when platform in ('paytm-android','paytm-ios') then 'Mini' else 'Main' end as platform_name
         from    pf_analytics.user_activity_track
         where   created_at::date >= '2024-09-01'
        ) as  b
          on  a.user_id     = b.user_id
          and a.mnth        = b.mnth
          and b.created_at >= a.ir_date
qualify rn = 1
),

ir_user_base as (
select  a.user_id
      , a.ir_date
      , a.mnth
      , isnull(channel, 'Organic') as channel
      , isnull(esign_platform, 'Main') as esign_platform
      
      , g.created_at as first_visit_date
      , g.mnth as first_visit_mnth
      , g.platform_name as first_visit_platform
      
      , f.funds_add_date as fund_initiated_date
      , f.mnth as fund_initiated_mnth
      , f.platform_name as fund_initiated_platform
      
      , d.funds_add_date
      , d.mnth as funds_add_mnth
      , d.platform_name as funds_add_platform
      
      , e.traded_dt     as first_trade_date
      , e.mnth          as first_trade_mnth
      , e.platform_name as first_trade_platform
      
      , case when esign_platform = 'Mini' and (funds_add_platform = 'Main' or first_trade_platform = 'Main') then 'Yes' else 'No' end as upgrade_flag
from     ir_base            as  a
                            left join
         platform_info      as  b
                            on  a.user_id = b.user_id
                            left join
         channel_info       as  c
                            on  a.user_id = c.user_id
                            left join
         fund_add_success   as  d
                            on  a.user_id = d.customer_id
                            left join
         first_trade_trans  as  e
                            on  a.user_id = e.client_id
                            left join
         fund_add_all_trans as  f
                            on  a.user_id = f.customer_id
                            left join
         visits_base        as  g
                            on  a.user_id = g.user_id
),

final_mtd_base as (
select user_id, ir_date, mnth, channel, esign_platform, upgrade_flag
     , case when first_visit_mnth = mnth then first_visit_date     end as first_visit_date
     , case when first_visit_mnth = mnth then first_visit_mnth     end as first_visit_mnth
     , case when first_visit_mnth = mnth then first_visit_platform end as first_visit_platform
     
     , case when fund_initiated_mnth = mnth then fund_initiated_date     end as fund_initiated_date
     , case when fund_initiated_mnth = mnth then fund_initiated_mnth     end as fund_initiated_mnth
     , case when fund_initiated_mnth = mnth then fund_initiated_platform end as fund_initiated_platform
     
     , case when funds_add_mnth = mnth then funds_add_date     end as funds_add_date
     , case when funds_add_mnth = mnth then funds_add_mnth     end as funds_add_mnth
     , case when funds_add_mnth = mnth then funds_add_platform end as funds_add_platform
     
     , case when first_trade_mnth = mnth then first_trade_date     end as first_trade_date
     , case when first_trade_mnth = mnth then first_trade_mnth     end as first_trade_mnth
     , case when first_trade_mnth = mnth then first_trade_platform end as first_trade_platform
from   ir_user_base
)

select aa.dt, aa.platform_name, aa.channel, aa.upgrade_flag
     , isnull(ir_users        , 0) as ir_users
     , isnull(mau             , 0) as mau
     , isnull(funds_initiated , 0) as funds_initiated
     , isnull(funds_added     , 0) as funds_added
     , isnull(first_trade_done, 0) as first_trade_done
from (select   ir_date as dt, mnth, channel, esign_platform as platform_name, upgrade_flag
      from   ( select  distinct ir_date, mnth  from final_mtd_base) as a cross join
             ( select  distinct channel        from final_mtd_base) as b cross join
             ( select  distinct esign_platform from final_mtd_base) as c cross join
             ( select  distinct upgrade_flag   from final_mtd_base) as d                                                                                                                                      ) as  aa
                                                                                                                                                                                                                left join
     (select ir_date             as dt,                        mnth, esign_platform          as platform_name, channel, upgrade_flag, count(*) as ir_users         from final_mtd_base group by 1, 2, 3, 4, 5 ) as  a
                                                                                                                                                                                                                on  aa.dt            = a.dt
                                                                                                                                                                                                                and aa.mnth          = a.mnth
                                                                                                                                                                                                                and aa.channel       = a.channel
                                                                                                                                                                                                                and aa.platform_name = a.platform_name
                                                                                                                                                                                                                and aa.upgrade_flag  = a.upgrade_flag
                                                                                                                                                                                                                left join
     (select first_visit_date    as dt, first_visit_mnth    as mnth, first_visit_platform    as platform_name, channel, upgrade_flag, count(*) as mau              from final_mtd_base group by 1, 2, 3, 4, 5 ) as  b
                                                                                                                                                                                                                on  aa.dt            = b.dt
                                                                                                                                                                                                                and aa.mnth          = b.mnth
                                                                                                                                                                                                                and aa.channel       = b.channel
                                                                                                                                                                                                                and aa.platform_name = b.platform_name
                                                                                                                                                                                                                and aa.upgrade_flag  = b.upgrade_flag
                                                                                                                                                                                                                left join
     (select fund_initiated_date as dt, fund_initiated_mnth as mnth, fund_initiated_platform as platform_name, channel, upgrade_flag, count(*) as funds_initiated  from final_mtd_base group by 1, 2, 3, 4, 5 ) as  c
                                                                                                                                                                                                                on  aa.dt            = c.dt
                                                                                                                                                                                                                and aa.mnth          = c.mnth
                                                                                                                                                                                                                and aa.channel       = c.channel
                                                                                                                                                                                                                and aa.platform_name = c.platform_name
                                                                                                                                                                                                                and aa.upgrade_flag  = c.upgrade_flag
                                                                                                                                                                                                                left join
     (select funds_add_date      as dt, funds_add_mnth      as mnth, funds_add_platform      as platform_name, channel, upgrade_flag, count(*) as funds_added      from final_mtd_base group by 1, 2, 3, 4, 5 ) as  d
                                                                                                                                                                                                                on  aa.dt            = d.dt
                                                                                                                                                                                                                and aa.mnth          = d.mnth
                                                                                                                                                                                                                and aa.channel       = d.channel
                                                                                                                                                                                                                and aa.platform_name = d.platform_name
                                                                                                                                                                                                                and aa.upgrade_flag  = d.upgrade_flag
                                                                                                                                                                                                                left join
     (select first_trade_date    as dt, first_trade_mnth    as mnth, first_trade_platform    as platform_name, channel, upgrade_flag, count(*) as first_trade_done from final_mtd_base group by 1, 2, 3, 4, 5 ) as  e
                                                                                                                                                                                                                on  aa.dt            = e.dt
                                                                                                                                                                                                                and aa.mnth          = e.mnth
                                                                                                                                                                                                                and aa.channel       = e.channel
                                                                                                                                                                                                                and aa.platform_name = e.platform_name
                                                                                                                                                                                                                and aa.upgrade_flag  = e.upgrade_flag;
