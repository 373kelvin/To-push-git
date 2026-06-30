-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-ir_user_platform_info
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-ir_user_platform_info
-- fetched_at: 2026-06-30 04:14:40
--
truncate table analytics_team.ir_user_platform_info;

insert into analytics_team.ir_user_platform_info 
with 
ir_base as (
select user_id, readiness_date::date as ir_date
from   mf_paytmmoney.ir_users
where  financial_product = 'EQUITY'
and    sub_product = 'CASH'
and    readiness_date is not null
and    user_id not in (select user_id from analytics_team.ir_user_platform_info)
),

esign_platform as (
select iru.user_id
     , JSON_EXTRACT_PATH_TEXT(ued.enc_remarks, 'platform') as platform_name
From   ir_base                              as  iru 
                                            left join
       mf_paytmmoney.onboarding_document    as  od 
                                            on  od.user_id           = iru.user_id
                                            and od.financial_product = 'EQUITY'
                                            and od.sub_product       = 'ALL'
                                            and od.doc_type          = 'EQUITY_AOF'
                                            left join
       mf_paytmmoney.user_esign_details     as  ued
                                            on  od.esign_id = ued.id
                                            and od.user_id  = ued.user_id
                                            and ued.document_id = 5
),

esign_platform1 as (
select iru.user_id
     , JSON_EXTRACT_PATH_TEXT(ued.enc_remarks, 'platform') as platform_name
From   ir_base                              as  iru 
                                            left join
       mf_paytmmoney.onboarding_document    as  od 
                                            on  od.user_id           = iru.user_id
                                            and od.financial_product = 'EQUITY'
                                            and od.sub_product       = 'ALL'
                                            and od.doc_type          = 'EQUITY_AOF'
                                            left join
       mf_paytmmoney.esign_user_details     as  ued
                                            on  od.esign_id = ued.id
                                            and od.user_id  = ued.user_id
                                            and ued.document_id = 5
),

optins as (
select user_id::varchar as user_id
     , case when remarks like '%paytm-android%' then 'paytm-android'
            when remarks like '%paytm-ios%'     then 'paytm-ios'
            when remarks like '%android%'       then 'android'
            when remarks like '%ios%'           then 'ios'
            when remarks like '%p4b%'           then 'p4b'
            when remarks like '%ibl%'           then 'ibl'
            when remarks like '%web%'           then 'web'
            else 'other'
            end as platform_name
from   mf_paytmmoney.user_onboarding_journey
where  onboarding_step = 'PRODUCT_OPTED_IN'
and    financial_product = 'EQUITY'
),

final_base as (
select   a.user_id, a.ir_date
       , b.platform_name  as esign_platform
       , b1.platform_name as esign_platform1
       , c.platform_name  as optin_platform
       , coalesce(esign_platform, esign_platform1, optin_platform) as platform
from     ir_base             as a
                             left join
         esign_platform      as b
                             on a.user_id = b.user_id
                             left join
         esign_platform1     as b1
                             on a.user_id = b1.user_id
                             left join
         optins              as c
                             on a.user_id = c.user_id
)

select user_id, platform
from   final_base;
