-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-Incremental-channel_new_attribution
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-Incremental-channel_new_attribution
-- fetched_at: 2026-06-30 04:41:48
--
insert into analytics_team.user_level_channel_new_attribution
with signups as (
select   user_id
       , date(created_at) as signup_date
       , JSON_EXTRACT_PATH_TEXT(enc_x_user_agent, 'platform') as platform_name
from     mf_paytmmoney.user_profiles
where    user_id not in (select user_id from analytics_team.user_level_channel_New_Attribution)
),

affiliate as (
select distinct user_id::varchar as user_id
from   mf_paytmmoney.referral_info
where  lower(referred_by) not   in ('test_affiliate','PMLASC') 
and    lower(referred_by) not like  'pbc%'
and    lower(referred_by_type)  in ('affiliate') 
and    user_id is not null
),

rne as (
select distinct user_id::varchar as user_id
from   mf_paytmmoney.referral_info
where  lower(referred_by_type) like ('%customer%')
),

paytm as (
select distinct user_id::varchar as user_id
from   mf_paytmmoney.referral_info
where  lower(referred_by_type) in ('mini', 'paytm_main')
),

p4b as (
select distinct user_id::varchar as user_id
from   mf_paytmmoney.referral_info
where  lower(referred_by_type) like ('%p4b%')
),

social as (
select distinct user_id::varchar as user_id
from   mf_paytmmoney.referral_info
where  lower(referred_by_type) in ('soc_main')
)

select user_id
     , case when affiliate is not null then 'Affiliate'
            when rne       is not null then 'R&E'
            when paytm     is not null then 'Paytm'
            when p4b       is not null then 'P4B'
            when social    is not null then 'Social'
            when platform_name like '%paytm%' or platform_name like '%p4b%' then 'Paytm'
            else 'Organic'
            end as channel
from  (
select   a.user_id
       , a.platform_name
       , case when c.user_id is not null then a.user_id end as affiliate
       , case when d.user_id is not null then a.user_id end as rne
       , case when e.user_id is not null then a.user_id end as paytm
       , case when f.user_id is not null then a.user_id end as p4b
       , case when g.user_id is not null then a.user_id end as social
from     signups       as a
                       left join
         affiliate     as c
                       on a.user_id = c.user_id
                       left join
         rne           as d
                       on a.user_id = d.user_id
                       left join
         paytm         as e
                       on a.user_id = e.user_id
                       left join
         p4b           as f
                       on a.user_id = f.user_id
                       left join
         social        as g
                       on a.user_id = g.user_id
  );
