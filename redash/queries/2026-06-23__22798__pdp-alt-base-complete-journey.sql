-- Redash query export
-- id: 22798
-- name: PDP alt base complete journey
-- created_at: 2026-05-29T00:59:37.571Z
-- updated_at: 2026-06-23T21:54:10.839Z
-- tags: (none)
-- categories: pdp_alt_base, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--create table analytics_team.pdp_alt_base_journey as

with  cte_user_base as (
    select  user_id as user_id
    from analytics_team.analytics_team_pdp_alt_base
),

journey_cte as (
select  user_id::varchar as user_id
      , case when remarks like '%h5AppVersion%' then 'New_Journey'
             else 'Old_Journey'
        end as journey
from    mf_paytmmoney.user_onboarding_journey
where   onboarding_step = 'PRODUCT_OPTED_IN'
and     financial_product = 'EQUITY'
and     user_id::varchar in (select user_id from cte_user_base)
),

channel_info as (
select distinct user_id::varchar as user_id, channel
from   analytics_team.user_level_channel_new_attribution
where  user_id::varchar in (select user_id from cte_user_base)
),

prd_flow_base as (
select distinct user_id::varchar as user_id, workflow_type
from   mf_paytmmoney.user_onboarding_workflow_mapping
where  workflow_type in ('OPTIONAL_RPD_FLOW','QUICK_FLOW')
and    user_id::varchar in (select user_id from cte_user_base)
),

platformcte as (
select  base.user_id::varchar as user_id
      , a.created_at::date as signup_date
      , to_char(a.created_at::date, 'Mon-YY') as signup_month
      , to_char(a.created_at::date, 'Mon YY') || '-' ||
        (case when to_char(a.created_at::date, 'dd')::int >= 1  and to_char(a.created_at::date, 'dd')::int <= 7  then 'W1'
              when to_char(a.created_at::date, 'dd')::int >= 8  and to_char(a.created_at::date, 'dd')::int <= 14 then 'W2'
              when to_char(a.created_at::date, 'dd')::int >= 15 and to_char(a.created_at::date, 'dd')::int <= 21 then 'W3'
              when to_char(a.created_at::date, 'dd')::int >= 22 and to_char(a.created_at::date, 'dd')::int <= 28 then 'W4'
              when to_char(a.created_at::date, 'dd')::int >= 29                                                  then 'W5'
              end
        ) as signup_week
      , case when enc_x_user_agent like '%"platform": "paytm-android"%' then 'Mini'
             when enc_x_user_agent like '%"platform": "paytm-ios"%'     then 'Mini'
             when enc_x_user_agent like '%"platform": "android"%'       then 'Main'
             when enc_x_user_agent like '%"platform": "ios"%'           then 'Main'
             when enc_x_user_agent like '%"platform": "p4b%'            then 'P4B'
             when enc_x_user_agent like '%"platform": "ibl%'            then 'IBL'
             when enc_x_user_agent like '%"platform": "%web%"%'         then 'Web'
             else JSON_EXTRACT_PATH_TEXT(enc_x_user_agent, 'platform')
             end as signup_platform1
      , isnull(signup_platform1, 'NA') as signup_platform
      , isnull(channel, 'Organic') as ob_source
      , isnull(journey, 'Old_Journey') as journey
      , isnull(workflow_type, 'DEFAULT_FLOW') as workflow_type
from    cte_user_base               as base
                                    left join
        mf_paytmmoney.user_profiles as a
                                    on base.user_id = a.user_id::varchar
                                    left join
        channel_info                as b
                                    on base.user_id = b.user_id
                                    left join
        journey_cte                 as c
                                    on base.user_id = c.user_id
                                    left join
        prd_flow_base               as d
                                    on base.user_id = d.user_id
),

user_onboarding_journey_cte as (
select user_id
     , min(created_at)            as created_at
     , min(optin_dt)              as optin_dt
     , min(plan_selected_dt)      as plan_selected_dt
     , min(bank_add_request_dt)   as bank_add_request_dt
     , min(tnc_accepted_dt)       as tnc_accepted_dt
     , min(segment_select_dt)     as segment_select_dt
     , min(fo_segment_select_dt)  as fo_segment_select_dt
     , min(mtf_segment_select_dt) as mtf_segment_select_dt
     , min(add_per_details_dt)    as add_per_details_dt
     , min(aof_verified_dt)       as aof_verified_dt
     , min(esign_dt)              as esign_dt
from (
    select user_id::varchar as user_id
         , created_at::date as created_at
         , case when onboarding_step = 'PRODUCT_OPTED_IN'                                                             then created_at::date end as optin_dt
         , case when onboarding_step = 'SUBSCRIPTION_FEE'                                                             then created_at::date end as plan_selected_dt
         , case when onboarding_step in ('BANK', 'RPD')         and sub_product = 'ALL'                               then created_at::date end as bank_add_request_dt
         , case when onboarding_step = 'TNC_ACCEPTED'                                                                 then created_at::date end as tnc_accepted_dt
         , case when onboarding_step = 'SEGMENT_SELECTED'       and sub_product <> 'MTF'                              then created_at::date end as segment_select_dt
         , case when onboarding_step = 'ADDITIONAL_PERSONAL_DETAILS'                                                  then created_at::date end as add_per_details_dt
         , case when onboarding_step = 'AOF_GENERATED'                                        and status = 'VERIFIED' then created_at::date end as aof_verified_dt
         , case when onboarding_step = 'E_SIGN'                 and sub_product = 'CASH'      and status = 'VERIFIED' then created_at::date end as esign_dt
         , case when onboarding_step = 'SEGMENT_SELECTED'       and sub_product = 'FO'        and status = 'VERIFIED' then created_at::date end as fo_segment_select_dt
         , case when onboarding_step = 'SEGMENT_SELECTED'       and sub_product = 'MTF'       and status = 'VERIFIED' then created_at::date end as mtf_segment_select_dt
    from   mf_paytmmoney.user_onboarding_journey
    where  financial_product = 'EQUITY'
    and    onboarding_step in ('ADDITIONAL_PERSONAL_DETAILS','BANK','RPD','TNC_ACCEPTED','SEGMENT_SELECTED','AOF_GENERATED','E_SIGN','PRODUCT_OPTED_IN','SUBSCRIPTION_FEE')
    and    user_id::varchar in (select user_id from cte_user_base)
) as a
group by 1
),

kyc_user_documents_cte as (
select user_id
     , min(created_at)          as created_at
     , min(pan_uploads_dt)      as pan_uploads_dt
     , min(photo_submitted_dt)  as photo_submitted_dt
     , min(sign_submitted_dt)   as sign_submitted_dt
from (
    select distinct
           user_id::varchar as user_id
         , created_at::date as created_at
         , case when doc_code_value = 2 then created_at::date end as pan_uploads_dt
         , case when doc_code_value = 1 then created_at::date end as photo_submitted_dt
         , case when doc_code_value = 6 then created_at::date end as sign_submitted_dt
    from   mf_kyc.kyc_user_documents
    where  doc_code_value in (1, 2, 6)
    and    user_id::varchar in (select user_id from cte_user_base)
) as a
group by 1
),

kyc_email as (
select   user_id::varchar as user_id
       , max(time_stamp_created::date) as email_verified_dt
from     mf_kyc.kyc_field_validation
where    field_name = 1
and      field_status_agent = 2
and      user_id::varchar in (select user_id from cte_user_base)
group by 1
),

kyc_mobile as (
select   user_id::varchar as user_id
       , max(time_stamp_created::date) as mobile_verified_dt
from     mf_kyc.kyc_field_validation
where    field_name = 4
and      field_status_agent = 2
and      user_id::varchar in (select user_id from cte_user_base)
group by 1
),

pan_cr as (
select   created_at::date as pan_created_date
       , user_id::varchar as user_id
from     mf_kyc.kyc_user_thirdparty_verification
where    user_id::varchar in (select user_id from cte_user_base)
),

aadhar_val as (
select   time_stamp_created::date as aadhar_validation_date
       , user_id::varchar as user_id
from     mf_kyc.kyc_field_validation
where    field_name = 10
and      verification_source in (2, 4)
and      user_id::varchar in (select user_id from cte_user_base)
),

all_doc as (
select   ob.user_id::varchar as user_id
       , fo
       , max(ob.created_at::date)           as all_docs_submit_date
       , count(distinct ob.onboarding_step) as total_steps_done
from     mf_paytmmoney.user_onboarding_journey ob
         left join (
             select user_id::varchar as cust_id, 1 as fo
             from   mf_paytmmoney.user_onboarding_journey
             where  financial_product = 'EQUITY'
             and    sub_product = 'FO'
             and    onboarding_step = 'SEGMENT_SELECTED'
             and    is_active = 1
             and    user_id::varchar in (select user_id from cte_user_base)
         ) fo_tbl on ob.user_id::varchar = fo_tbl.cust_id
where    ob.financial_product = 'EQUITY'
and      ob.sub_product <> 'MTF'
and      ob.onboarding_step in ('KYC','BANK_PROOF','PHOTOGRAPH','SIGNATURE','NOMINEE_EQUITY','ADDITIONAL_PERSONAL_DETAILS',
                                'KYC_EMAIL','KYC_MOBILE','BANK','TNC_ACCEPTED','SEGMENT_SELECTED','PROOF_OF_INCOME')
and      ob.user_id::varchar in (select user_id from cte_user_base)
group by ob.user_id::varchar, fo
having   total_steps_done >= (11 + nvl(fo, 0))
),

all_doc_final as (
select distinct
       all_docs_submit_date::date as all_docs_submit_date
     , user_id::varchar as user_id
from   all_doc
),

all_doc_verified as (
select   ob.user_id::varchar as user_id
       , fo
       , max(ob.created_at::date)           as all_docs_submit_date
       , count(distinct ob.onboarding_step) as total_steps_done
from     mf_paytmmoney.user_onboarding_journey ob
         left join (
             select user_id::varchar as cust_id, 1 as fo
             from   mf_paytmmoney.user_onboarding_journey
             where  financial_product = 'EQUITY'
             and    sub_product = 'FO'
             and    onboarding_step = 'SEGMENT_SELECTED'
             and    is_active = 1
             and    user_id::varchar in (select user_id from cte_user_base)
         ) fo_tbl on ob.user_id::varchar = fo_tbl.cust_id
where    ob.financial_product = 'EQUITY'
and      ob.sub_product <> 'MTF'
and      ob.onboarding_step in ('KYC','BANK_PROOF','PHOTOGRAPH','SIGNATURE','NOMINEE_EQUITY','ADDITIONAL_PERSONAL_DETAILS',
                                'KYC_EMAIL','KYC_MOBILE','BANK','TNC_ACCEPTED','SEGMENT_SELECTED','PROOF_OF_INCOME')
and      ob.status = 'VERIFIED'
and      ob.user_id::varchar in (select user_id from cte_user_base)
group by ob.user_id::varchar, fo
having   total_steps_done >= (11 + nvl(fo, 0))
),

all_doc_verified_final as (
select distinct
       all_docs_submit_date::date as all_docs_verified_date
     , user_id::varchar as user_id
from   all_doc_verified
),

ir_cte as (
select   user_id::varchar as user_id
       , min(case when sub_product = 'CASH' then readiness_date::date end) as readiness_date
       , min(case when sub_product = 'FO'   then readiness_date::date end) as fo_readiness_date
       , min(case when sub_product = 'MTF'  then readiness_date::date end) as mtf_readiness_date
from     mf_paytmmoney.ir_users
where    financial_product = 'EQUITY'
and      user_id::varchar in (select user_id from cte_user_base)
group by 1
),

funds_added as (
select   customer_id::varchar as user_id
       , min(created_at::date) as funds_add_date
from     eq_fms.fms_txn
where    fms_txn_type = 'C'
and      payment_status = 'S'
and      customer_id::varchar in (select user_id from cte_user_base)
group by customer_id::varchar
),

first_trade as (
select   client_id::varchar as user_id
       , min(good_till_days_date::date)                                                          as first_trade_date
       , min(case when segment = 'E' then good_till_days_date::date end)                         as eq_first_trade_date
       , min(case when segment = 'D' then good_till_days_date::date end)                         as fo_first_trade_date
       , min(case when segment = 'E' and product = 'F' then good_till_days_date::date end)       as mtf_first_trade_date
from     eq_summary.order_summary
where    traded_qty > 0
and      client_id::varchar in (select user_id from cte_user_base)
group by client_id::varchar
),

first_mf_cte as (
select   pm_user_id::varchar as user_id
       , min(transaction_date::date)                                                              as first_mf_transacted
       , min(case when pm_investment_type = 'SIP'     then transaction_date::date end)            as first_sip_date
       , min(case when pm_investment_type = 'LUMPSUM' then transaction_date::date end)            as first_lumpsum_date
from     mf_transaction.mf_transaction
where    pm_transaction_type = 'PURCHASE'
and      pm_payment_status   = 'PAYMENTDONE'
and      transaction_date is not null
and      pm_user_id::varchar in (select user_id from cte_user_base)
group by 1
),

nominee_cte as (
select   user_id::varchar as user_id
       , time_stamp_updated::date as nominee_submitted_date
from     mf_kyc.kyc_field_validation
where    field_name = 22
and      user_id::varchar in (select user_id from cte_user_base)
),

app_install_cte as (
select   user_id::varchar as user_id
       , min(created_at::date) as app_install_date
from     mf_communication.communication_user_device_mapping
where    user_id::varchar in (select user_id from cte_user_base)
group by 1
),

withdrawal_cte as (
select   a.user_id
       , case when ((total_payout - total_payin) between -10 and 10)
              and first_trade_date is null then 'YES' else 'NO'
         end as withdrawal_flag
from (
    select   customer_id::varchar as user_id
           , sum(case when fms_txn_type = 'C' and fms_status = 'S' then amount end) as total_payin
           , sum(case when fms_txn_type = 'D' and fms_status = 'S' then amount end) as total_payout
    from     eq_fms.fms_txn
    where    customer_id::varchar in (select user_id from cte_user_base)
    group by 1
) a
left join (
    select user_id, first_trade_date
    from   analytics_team.user_wise_onboarding
) b on a.user_id = b.user_id
),

fno_proof_cte as (
select   user_id::varchar as user_id
       , min(created_at::date) as fno_proof_submit_dt
from     mf_paytmmoney.user_onboarding_journey
where    financial_product = 'EQUITY'
and      onboarding_step = 'PROOF_OF_INCOME'
and      status = 'VERIFIED'
and      user_id::varchar in (select user_id from cte_user_base)
group by 1
),

etf_sip_first_cte as (
select   client_id::varchar as user_id
       , min(good_till_days_date::date) as etf_sip_first_dt
from     eq_summary.order_summary
where    exch_instrument_type = 'ETF'
and      platform_name = 'system-sip'
and      traded_qty > 0
and      client_id::varchar in (select user_id from cte_user_base)
group by 1
)

select   a.user_id, a.journey, a.workflow_type, a.ob_source, a.signup_platform, a.signup_date, a.signup_week, a.signup_month
       , optin_dt, plan_selected_dt, bank_add_request_dt, tnc_accepted_dt, segment_select_dt, add_per_details_dt, aof_verified_dt, esign_dt
       , pan_uploads_dt, photo_submitted_dt, sign_submitted_dt
       , case
             when least(coalesce(d.first_trade_date, k.first_mf_transacted),
                        coalesce(k.first_mf_transacted, d.first_trade_date)) is null then null
             else least(coalesce(d.first_trade_date, k.first_mf_transacted),
                        coalesce(k.first_mf_transacted, d.first_trade_date))
         end as any_product_first_trade
       , first_trade_date, eq_first_trade_date, fo_segment_select_dt, fo_readiness_date, fo_first_trade_date
       , mtf_segment_select_dt, mtf_readiness_date, mtf_first_trade_date
       , pan_created_date, aadhar_validation_date, all_docs_submit_date, all_docs_verified_date, readiness_date, funds_add_date, first_mf_transacted
       , email_verified_dt, mobile_verified_dt, nominee_submitted_date, first_sip_date, first_lumpsum_date, app_install_date::date, withdrawal_flag
       , fno_proof_submit_dt
       , etf_sip_first_dt
       , (current_timestamp + interval '5 hours 30 minutes') as updated_at
from     platformcte                 as a
                                     left join
         user_onboarding_journey_cte as b on a.user_id = b.user_id
                                     left join
         kyc_user_documents_cte      as c on a.user_id = c.user_id
                                     left join
         first_trade                 as d on a.user_id = d.user_id
                                     left join
         pan_cr                      as e on a.user_id = e.user_id
                                     left join
         aadhar_val                  as f on a.user_id = f.user_id
                                     left join
         all_doc_final               as g on a.user_id = g.user_id
                                     left join
         all_doc_verified_final      as h on a.user_id = h.user_id
                                     left join
         ir_cte                      as i on a.user_id = i.user_id
                                     left join
         funds_added                 as j on a.user_id = j.user_id
                                     left join
         first_mf_cte                as k on a.user_id = k.user_id
                                     left join
         kyc_email                   as l on a.user_id = l.user_id
                                     left join
         kyc_mobile                  as m on a.user_id = m.user_id
                                     left join
         nominee_cte                 as n on a.user_id = n.user_id
                                     left join
         app_install_cte             as o on a.user_id = o.user_id
                                     left join
         withdrawal_cte              as p on a.user_id = p.user_id
                                     left join
         fno_proof_cte               as q on a.user_id = q.user_id
                                     left join
         etf_sip_first_cte           as s on a.user_id = s.user_id
