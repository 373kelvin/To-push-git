-- Redash query export
-- id: 22521
-- name: New Query
-- created_at: 2026-05-16T07:32:13.387Z
-- updated_at: 2026-05-16T07:32:13.387Z
-- tags: (none)
-- categories: funnel
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with cte_ob_data_prep as 
(
select a.*
     , case 
    when readiness_date is null and fo_segment_select_dt is null then 'OTHERS'
    when readiness_date is not null and fo_segment_select_dt is null then 'OTHERS'
    when readiness_date is null and fo_segment_select_dt is not null then 'OTHERS'
    when fo_segment_select_dt >= readiness_date then 'POST IR'
    when fo_segment_select_dt < readiness_date then 'PRE IR'
    else 'UNKNOWN'
  end as fo_prepost_flag
  
     , case when b.user_id is not null then 'Existing to KRA' else 'New to KRA' end as flag_kra
     , case when c.user_id is not null then 1 else 0 end as flag_intent
from   analytics_team.ob_data_prep_temp_with_workflow_lk1 as a
                                                      left join
      (select distinct user_id
       from   mf_kyc.cvl_data_log
       where  log_type = 'DATA_DOWNLOAD'
       and    cvl_actual_status like '%KN'          ) as b
                                                      on a.user_id = b.user_id
                                                      left join
      (select distinct cast(user_id as varchar) as user_id
       from   mf_paytmmoney.user_onboarding_workflow_mapping
       where  intent = 1                                     ) as c
                                                               on a.user_id = c.user_id
)


select    'Closed' as funnel, 'Monthly-LMTD' as level, a.signup_month::varchar as dt_wk_mnth, ob_source as channel, signup_platform, journey, flag_kra, workflow_type, flag_intent
        , fo_prepost_flag
        , max(signup_date) as dated
        , count(distinct user_id) as signups
        , count(distinct case when optin_dt               >= startdt and optin_dt               <= enddt then user_id end) as optins
        , count(distinct case when plan_selected_dt       >= startdt and plan_selected_dt       <= enddt then user_id end) as plan_selected
        , count(distinct case when pan_created_date       >= startdt and pan_created_date       <= enddt then user_id end) as pan_created
        , count(distinct case when aadhar_validation_date >= startdt and aadhar_validation_date <= enddt then user_id end) as aadhar_validated
        , count(distinct case when pan_uploads_dt         >= startdt and pan_uploads_dt         <= enddt then user_id end) as pan_uploads
        , count(distinct case when photo_submitted_dt     >= startdt and photo_submitted_dt     <= enddt then user_id end) as photo_submitted
        , count(distinct case when sign_submitted_dt      >= startdt and sign_submitted_dt      <= enddt then user_id end) as sign_submitted
        , count(distinct case when bank_add_request_dt    >= startdt and bank_add_request_dt    <= enddt then user_id end) as bank_add_request
        , count(distinct case when tnc_accepted_dt        >= startdt and tnc_accepted_dt        <= enddt then user_id end) as tnc_accepted
        , count(distinct case when segment_select_dt      >= startdt and segment_select_dt      <= enddt then user_id end) as segment_selected
        , count(distinct case when add_per_details_dt     >= startdt and add_per_details_dt     <= enddt then user_id end) as add_per_details
        , count(distinct case when all_docs_submit_date   >= startdt and all_docs_submit_date   <= enddt then user_id end) as all_docs_submitted
        , count(distinct case when all_docs_verified_date >= startdt and all_docs_verified_date <= enddt then user_id end) as all_docs_verified
        , count(distinct case when aof_verified_dt        >= startdt and aof_verified_dt        <= enddt then user_id end) as aof_verified
        , count(distinct case when esign_dt               >= startdt and esign_dt               <= enddt then user_id end) as esign
        , count(distinct case when readiness_date         >= startdt and readiness_date         <= enddt then user_id end) as ir
        , count(distinct case when funds_add_date         >= startdt and funds_add_date         <= enddt then user_id end) as funds_added
        , count(distinct case when first_trade_date       >= startdt and first_trade_date       <= enddt then user_id end) as first_trade_done
        , count(distinct case when eq_first_trade_date    >= startdt and eq_first_trade_date    <= enddt then user_id end) as eq_first_trade_done
        , count(distinct case when fo_first_trade_date    >= startdt and fo_first_trade_date    <= enddt then user_id end) as fo_first_trade_done
        , count(distinct case when fo_segment_select_dt   >= startdt and fo_segment_select_dt   <= enddt then user_id end) as fo_segment_selected_done
        , count(distinct case when fo_readiness_date      >= startdt and fo_readiness_date      <= enddt then user_id end) as fo_ir_done
        , count(distinct case when mtf_segment_select_dt  >= startdt and mtf_segment_select_dt  <= enddt then user_id end) as mtf_segment_selected_done
        , count(distinct case when mtf_readiness_date     >= startdt and mtf_readiness_date     <= enddt then user_id end) as mtf_ir_done
        , count(distinct case when mtf_first_trade_date   >= startdt and mtf_first_trade_date   <= enddt then user_id end) as mtf_first_trade_done
        , count(distinct case when first_mf_transacted    >= startdt and first_mf_transacted    <= enddt then user_id end) as first_mf_transaction_done
        , count(distinct case when email_verified_dt      >= startdt and email_verified_dt      <= enddt then user_id end) as email_kyc_done
        , count(distinct case when mobile_verified_dt     >= startdt and mobile_verified_dt     <= enddt then user_id end) as mobile_kyc_done
        , count(distinct case when nominee_submitted_date >= startdt and nominee_submitted_date <= enddt then user_id end) as nominee_submitted_done
        , count(distinct case when first_sip_date         >= startdt and first_sip_date         <= enddt then user_id end) as first_sip_done
        , count(distinct case when first_lumpsum_date     >= startdt and first_lumpsum_date     <= enddt then user_id end) as first_lumpsum_done
        , count(distinct case when app_install_date       >= startdt and app_install_date       <= enddt then user_id end) as app_install_done
        , count(distinct case when esign_dt               >= startdt and esign_dt               <= enddt and withdrawal_flag='YES' then user_id end) as churn_by_fund
        , count(distinct case when fno_proof_submit_dt >= startdt and fno_proof_submit_dt <= enddt then user_id end) as fno_proof_submit_done
        , count(distinct case when etf_sip_first_dt    >= startdt and etf_sip_first_dt    <= enddt then user_id end) as etf_sip_new_users_total
        , count(distinct case when etf_sip_first_dt    >= startdt and etf_sip_first_dt    <= enddt and first_sip_date is not null then user_id end) as etf_sip_new_users_mf
        , count(distinct case when any_product_first_trade >= startdt and any_product_first_trade <= enddt then user_id end) as any_product_first_trade_done

        
from      cte_ob_data_prep as a
                                      left join
         ( select   signup_month, min(signup_date) as startdt, max(signup_date) as enddt
          from   
          (select distinct signup_month,signup_date, trade_dt from cte_ob_data_prep  a 
          left join 
          (SELECT trade_dt 
FROM analytics_team.prt_trading_days_rnk
WHERE rnk = (
    SELECT MAX(rnk)
    FROM analytics_team.prt_trading_days_rnk
    WHERE trade_dt >= DATE_TRUNC('month', CURRENT_DATE)
)) b 

on to_char(signup_date,'yyyy-mm') = to_char(trade_dt,'yyyy-mm'))
where signup_date<=trade_dt
         
          group by signup_month) as b
          on a.signup_month = b.signup_month
where     signup_date >= date(to_char(current_date - interval '12' month,'yyyy-mm-01')) and signup_date<=enddt
--and       cast(to_char(date(signup_date), 'dd') as int) <= cast(to_char(current_date, 'dd') as int)
group by  1, 2, 3, 4, 5, 6, 7, 8, 9, 10
