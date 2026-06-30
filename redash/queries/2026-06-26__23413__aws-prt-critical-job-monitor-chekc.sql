-- Redash query export
-- id: 23413
-- name: AWS PRT critical job monitor chekc
-- created_at: 2026-06-26T21:35:31.285Z
-- updated_at: 2026-06-26T22:25:30.708Z
-- tags: (none)
-- categories: lk1_ob_data_prep, monitoring
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
CREATE OR REPLACE PROCEDURE analytics_team.sp_refresh_lk1(p_triggered_by VARCHAR)
AS $$
DECLARE
  v_run_id      INT;
  v_pid         INT;
  v_rows_before BIGINT;
  v_rows_after  BIGINT;
  v_data_as_of  TIMESTAMP;
  v_err         VARCHAR(1000);
  
BEGIN

  SELECT pg_backend_pid() INTO v_pid;

  IF EXISTS (
    SELECT 1 FROM analytics_team.prt_lk1_job_log
    WHERE status = 'STARTED'
    AND DATEDIFF(minute, started_at, GETDATE()) < 30
  ) THEN
    RAISE EXCEPTION 'Job already running. Aborting to prevent overlap.';
  END IF;

  SELECT COUNT(*) INTO v_rows_before
  FROM analytics_team.ob_data_prep_temp_with_workflow_lk1;

  INSERT INTO analytics_team.prt_lk1_job_log
    (job_name, status, triggered_by, started_at, rows_before, session_pid)
  VALUES
    ('lk1_refresh', 'STARTED', p_triggered_by, GETDATE(), v_rows_before, v_pid);
  COMMIT

  SELECT MAX(run_id) INTO v_run_id
  FROM analytics_team.prt_lk1_job_log
  WHERE job_name = 'lk1_refresh';

  DROP TABLE IF EXISTS analytics_team.ob_data_prep_temp_with_workflow_lk1_stg;
  COMMIT

  CREATE TABLE analytics_team.ob_data_prep_temp_with_workflow_lk1_stg
  (LIKE analytics_team.ob_data_prep_temp_with_workflow_lk1);
  COMMIT

  INSERT INTO analytics_team.ob_data_prep_temp_with_workflow_lk1_stg
  -- PASTE YOUR LK1 QUERY HERE (starts directly with WITH, no outer brackets)
  
   --** THIS WAS LK2 orignally **--
    with cte_user_base as (
      select
        distinct user_id
      from
        (
          select
            cast(user_id as varchar) as user_id
          from
            mf_paytmmoney.user_profiles
          where
            date(created_at) >= date(
              to_char(current_date - interval '12' month, 'yyyy-mm-01')
            )
          union all
          select
            cast(user_id as varchar) as user_id
          from
            mf_kyc.kyc_user_thirdparty_verification
          where
            date(created_at) >= date(
              to_char(current_date - interval '12' month, 'yyyy-mm-01')
            )
          union all
          select
            cast(user_id as varchar) as user_id
          from
            mf_kyc.kyc_field_validation
          where
            date(time_stamp_updated) >= date(
              to_char(current_date - interval '12' month, 'yyyy-mm-01')
            )
          union all
          select
            cast(user_id as varchar) as user_id
          from
            mf_paytmmoney.ir_users
          where
            date(readiness_date) >= date(
              to_char(current_date - interval '12' month, 'yyyy-mm-01')
            )
          union all
          select
            cast(user_id as varchar) as user_id
          from
            mf_paytmmoney.user_onboarding_journey
          where
            date(created_at) >= date(
              to_char(current_date - interval '12' month, 'yyyy-mm-01')
            )
          union all
          select
            cast(user_id as varchar) as user_id
          from
            mf_kyc.kyc_user_documents
          where
            date(created_at) >= date(
              to_char(current_date - interval '12' month, 'yyyy-mm-01')
            )
          union all
          select
            cast(client_id as varchar) as user_id
          from
            eq_summary.order_summary
          where
            traded_qty > 0
          group by
            1
          having
            min(good_till_days_date) >= date(
              to_char(current_date - interval '12' month, 'yyyy-mm-01')
            )
          union all
          select
            cast(customer_id as varchar) as user_id
          from
            eq_fms.fms_txn
          where
            fms_txn_type = 'C'
            and payment_status = 'S'
          group by
            1
          having
            min(created_at :: date) >= date(
              to_char(current_date - interval '12' month, 'yyyy-mm-01')
            )
          union all
          select
            cast(pm_user_id as varchar) as user_id
          from
            mf_transaction.mf_transaction
          where
            pm_transaction_type = 'PURCHASE' -- and      pm_transaction_status = 'SUCCESS'
            and pm_payment_status = 'PAYMENTDONE'
            and transaction_date is not null
          group by
            1
          having
            min(transaction_date :: date) >= date(
              to_char(current_date - interval '12' month, 'yyyy-mm-01')
            )
          union all
          select
            cast(user_id as varchar) as user_id
          from
            mf_kyc.kyc_field_validation
          where
            field_name in (1, 4)
            and field_status_agent = 2
            and date(time_stamp_updated) >= date(
              to_char(current_date - interval '12' month, 'yyyy-mm-01')
            )
        ) as a
    ),
    -- prepare user base for recent 12 months activities ##End
    journey_cte as (
      select
        cast(user_id as varchar) as user_id,
        case
          when remarks like '%h5AppVersion%' then 'New_Journey'
          else 'Old_Journey'
        end as journey
      from
        mf_paytmmoney.user_onboarding_journey
      where
        onboarding_step = 'PRODUCT_OPTED_IN'
        and financial_product = 'EQUITY'
    ),
    channel_info as (
      select
        distinct user_id :: varchar as user_id,
        channel
      from
        analytics_team.user_level_channel_new_attribution
    ),
    prd_flow_base as (
      select
        distinct user_id :: varchar as user_id,
        workflow_type
      from
        mf_paytmmoney.user_onboarding_workflow_mapping
      where
        workflow_type in ('OPTIONAL_RPD_FLOW', 'QUICK_FLOW')
    ),
    platformcte as(
      select
        cast(base.user_id as varchar) as user_id,
        date(a.created_at) as signup_date,
        to_char(date(a.created_at), 'Mon-YY') as signup_month,
        to_char(date(a.created_at), 'Mon YY') || '-' || (
          case
            when cast(to_char(date(a.created_at), 'dd') as int) >= 1
            and cast(to_char(date(a.created_at), 'dd') as int) <= 7 then 'W1'
            when cast(to_char(date(a.created_at), 'dd') as int) >= 8
            and cast(to_char(date(a.created_at), 'dd') as int) <= 14 then 'W2'
            when cast(to_char(date(a.created_at), 'dd') as int) >= 15
            and cast(to_char(date(a.created_at), 'dd') as int) <= 21 then 'W3'
            when cast(to_char(date(a.created_at), 'dd') as int) >= 22
            and cast(to_char(date(a.created_at), 'dd') as int) <= 28 then 'W4'
            when cast(to_char(date(a.created_at), 'dd') as int) >= 29 then 'W5'
          end
        ) as signup_week,
        case
          when enc_x_user_agent like '%"platform": "paytm-android"%' then 'Mini'
          when enc_x_user_agent like '%"platform": "paytm-ios"%' then 'Mini'
          when enc_x_user_agent like '%"platform": "android"%' then 'Main'
          when enc_x_user_agent like '%"platform": "ios"%' then 'Main'
          when enc_x_user_agent like '%"platform": "p4b%' then 'P4B'
          when enc_x_user_agent like '%"platform": "ibl%' then 'IBL'
          when enc_x_user_agent like '%"platform": "%web%"%' then 'Web'
          else JSON_EXTRACT_PATH_TEXT(enc_x_user_agent, 'platform')
        end as signup_platform1,
        isnull(signup_platform1, 'NA') as signup_platform,
        isnull(channel, 'Organic') as ob_source,
        isnull(journey, 'Old_Journey') as journey,
        isnull(workflow_type, 'DEFAULT_FLOW') as workflow_type
      from
        cte_user_base as base
        left join mf_paytmmoney.user_profiles as a on base.user_id = cast(a.user_id as varchar)
        left join channel_info as b on base.user_id = b.user_id
        left join journey_cte as c on base.user_id = c.user_id
        left join prd_flow_base as d on base.user_id = d.user_id
    ),
    user_onboarding_journey_cte as (
      select
        user_id,
        min(created_at) as created_at,
        min(optin_dt) as optin_dt,
        min(plan_selected_dt) as plan_selected_dt,
        min(bank_add_request_dt) as bank_add_request_dt,
        min(tnc_accepted_dt) as tnc_accepted_dt,
        min(segment_select_dt) as segment_select_dt,
        min(fo_segment_select_dt) as fo_segment_select_dt,
        min(mtf_segment_select_dt) as mtf_segment_select_dt,
       -- min(add_per_details_dt) as add_per_details_dt,
        min(aof_verified_dt) as aof_verified_dt,
        min(esign_dt) as esign_dt
      from
        (
          select
            cast(user_id as varchar) as user_id,
            created_at :: date as created_at,
            case
              when onboarding_step = 'PRODUCT_OPTED_IN' then created_at :: date
            end as optin_dt,
            case
              when onboarding_step = 'SUBSCRIPTION_FEE' then created_at :: date
            end as plan_selected_dt,
            case
              when onboarding_step IN ('BANK', 'RPD','BANK_PROOF')
              and status  in ('VERIFIED','SUBMITTED')
              and sub_product = 'ALL' then updated_at :: date
            end as bank_add_request_dt,
            case
              when onboarding_step = 'TNC_ACCEPTED' then created_at :: date
            end as tnc_accepted_dt,
            case
              when onboarding_step = 'SEGMENT_SELECTED'
              and sub_product <> 'MTF' then updated_at :: date
            end as segment_select_dt,
            
            -- case
            --   when onboarding_step = 'ADDITIONAL_PERSONAL_DETAILS' then created_at :: date
            -- end as add_per_details_dt,
            
            case
              when onboarding_step = 'AOF_GENERATED'
              and status = 'VERIFIED' then updated_at :: date
            end as aof_verified_dt,
            case
              when onboarding_step = 'E_SIGN'
              and sub_product = 'CASH'
              and status = 'VERIFIED' then updated_at :: date
            end as esign_dt,
            case
              when onboarding_step = 'SEGMENT_SELECTED'
              and sub_product = 'FO'
              and status = 'VERIFIED' then updated_at :: date
            end as fo_segment_select_dt,
            case
              when onboarding_step = 'SEGMENT_SELECTED'
              and sub_product = 'MTF'
              and status = 'VERIFIED' then updated_at :: date
            end as mtf_segment_select_dt
          from
            mf_paytmmoney.user_onboarding_journey
          where
            financial_product = 'EQUITY'
            and onboarding_step IN (
              'ADDITIONAL_PERSONAL_DETAILS',
              'BANK',
              'RPD',
              'TNC_ACCEPTED',
              'SEGMENT_SELECTED',
              'AOF_GENERATED',
              'E_SIGN',
              'PRODUCT_OPTED_IN',
              'SUBSCRIPTION_FEE'
            )
        ) as a
      group by
        1
    ),
    kyc_user_documents_cte as (
      select
        user_id,
        min(created_at) as created_at,
        min(pan_uploads_dt) as pan_uploads_dt,
        min(photo_submitted_dt) as photo_submitted_dt,
        min(sign_submitted_dt) as sign_submitted_dt
      from
        (
          select
            distinct cast(user_id as varchar) as user_id,
            created_at :: date as created_at,
            case
              when doc_code_value = 2 then created_at :: date
            end as pan_uploads_dt,
            case
              when doc_code_value = 1 then created_at :: date
            end as photo_submitted_dt,
            case
              when doc_code_value = 6 then created_at :: date
            end as sign_submitted_dt
          from
            mf_kyc.kyc_user_documents
          where
            doc_code_value IN (1, 2, 6)
        ) as a
      group by
        1
    ),
    -- kyc_email as (
    -- SELECT distinct DATE(time_stamp_created) AS email_verified_dt, user_id
    -- FROM   mf_kyc.kyc_field_validation
    -- WHERE  field_name = 1
    -- and    field_status_agent = 2
    -- ),
    -- kyc_mobile as (
    -- SELECT distinct DATE(time_stamp_created) AS mobile_verified_dt, user_id
    -- FROM   mf_kyc.kyc_field_validation
    -- WHERE  field_name = 4
    -- and    field_status_agent = 2
    -- ),
    kyc_email as (
      SELECT
        user_id,
        max(date(time_stamp_updated)) AS email_verified_dt
      FROM
        mf_kyc.kyc_field_validation
      WHERE
        field_name = 1
        and field_status_agent = 2
      group by
        1
    ),
    kyc_mobile as (
      SELECT
        user_id,
        max(date(time_stamp_updated)) AS mobile_verified_dt
      FROM
        mf_kyc.kyc_field_validation
      WHERE
        field_name = 4
        and field_status_agent = 2
      group by
        1
    ),
    pan_cr as (
      select
        date(created_at) as pan_created_date,
        cast(user_id as varchar) as user_id
      from
        mf_kyc.kyc_user_thirdparty_verification
    ),
    aadhar_val as (
      select
        date(kv.time_stamp_updated) AS aadhar_validation_date,
        cast(user_id as varchar) as user_id
      from
        mf_kyc.kyc_field_validation kv
      where
        kv.field_name = 10
       -- and kv.verification_source IN (0,2, 4)
        and kv.field_status_agent = 2
    ),
    all_doc as (
      select
        user_id,
        fo,
        max(date(created_at)) as all_docs_submit_date,
        count(distinct onboarding_step) as total_steps_done
      from
        mf_paytmmoney.user_onboarding_journey ob
        left join (
          select
            user_id as cust_id,
            1 as fo
          from
            mf_paytmmoney.user_onboarding_journey
          where
            financial_product = 'EQUITY'
            and sub_product = 'FO'
            and onboarding_step = 'SEGMENT_SELECTED'
            and is_active = 1
        ) fo_tbl on ob.user_id = fo_tbl.cust_id
      where
        financial_product = 'EQUITY'
        and sub_product <> 'MTF'
        and onboarding_step in (
          'KYC',
          'BANK_PROOF',
          'PHOTOGRAPH',
          'SIGNATURE',
          'NOMINEE_EQUITY',
          'ADDITIONAL_PERSONAL_DETAILS',
          'KYC_EMAIL',
          'KYC_MOBILE',
          'BANK',
          'TNC_ACCEPTED',
          'SEGMENT_SELECTED',
          'PROOF_OF_INCOME'
        )
      group by
        user_id,
        fo
      having
        total_steps_done >= (11 + nvl(fo, 0))
    ),
    all_doc_final as (
      select
        distinct all_docs_submit_date :: date as all_docs_submit_date,
        cast(user_id as varchar) as user_id
      from
        all_doc
    ),
    all_doc_verified as (
      select
        user_id,
        fo,
        max(date(created_at)) as all_docs_submit_date,
        count(distinct onboarding_step) as total_steps_done
      from
        mf_paytmmoney.user_onboarding_journey ob
        left join (
          select
            user_id as cust_id,
            1 as fo
          from
            mf_paytmmoney.user_onboarding_journey
          where
            financial_product = 'EQUITY'
            and sub_product = 'FO'
            and onboarding_step = 'SEGMENT_SELECTED'
            and is_active = 1
        ) fo_tbl on ob.user_id = fo_tbl.cust_id
      where
        financial_product = 'EQUITY'
        and sub_product <> 'MTF'
        and onboarding_step in (
          'KYC',
          'BANK_PROOF',
          'PHOTOGRAPH',
          'SIGNATURE',
          'NOMINEE_EQUITY',
          'ADDITIONAL_PERSONAL_DETAILS',
          'KYC_EMAIL',
          'KYC_MOBILE',
          'BANK',
          'TNC_ACCEPTED',
          'SEGMENT_SELECTED',
          'PROOF_OF_INCOME'
        )
        and status = 'VERIFIED'
      group by
        user_id,
        fo
      having
        total_steps_done >= (11 + nvl(fo, 0))
    ),
    all_doc_verified_final as (
      select
        distinct all_docs_submit_date :: date as all_docs_verified_date,
        cast(user_id as varchar) as user_id
      from
        all_doc_verified
    ),
    ir_cte as (
      select
        distinct cast(user_id as varchar) as user_id,
        min(
          case
            when sub_product = 'CASH' then readiness_date :: date
          end
        ) as readiness_date,
        min(
          case
            when sub_product = 'FO' then readiness_date :: date
          end
        ) as fo_readiness_date,
        min(
          case
            when sub_product = 'MTF' then readiness_date :: date
          end
        ) as mtf_readiness_date
      from
        mf_paytmmoney.ir_users
      where
        financial_product = 'EQUITY'
      group by
        1
    ),
    funds_added as(
      select
        cast(customer_id as varchar) as user_id,
        min(date(created_at)) AS funds_add_date
      from
        eq_fms.fms_txn
      where
        fms_txn_type = 'C'
        and payment_status = 'S'
      group by
        customer_id
    ),
    first_trade as(
      select
        cast(client_id as varchar) as user_id,
        min(date(good_till_days_date)) AS first_trade_date,
        min(
          case
            when segment = 'E' then good_till_days_date :: date
          end
        ) as eq_first_trade_date,
        min(
          case
            when segment = 'D' then good_till_days_date :: date
          end
        ) as fo_first_trade_date,
        min(
          case
            when segment = 'E'
            and product = 'F' then good_till_days_date :: date
          end
        ) as mtf_first_trade_date
      from
        eq_summary.order_summary
      where
        traded_qty > 0
      group by
        client_id
    ),
    first_mf_cte as (
      select
        cast(pm_user_id as varchar) as user_id,
        min(transaction_date :: date) as first_mf_transacted,
        MIN(
          CASE
            WHEN pm_investment_type = 'SIP' THEN transaction_date :: date
          END
        ) AS first_sip_date,
        MIN(
          CASE
            WHEN pm_investment_type = 'LUMPSUM' THEN transaction_date :: date
          END
        ) AS first_lumpsum_date
      from
        mf_transaction.mf_transaction
      where
        pm_transaction_type = 'PURCHASE' -- and      pm_transaction_status = 'SUCCESS'
        and pm_payment_status = 'PAYMENTDONE'
        and transaction_date is not null
      group by
        1
    ),
    nominee_cte as (
      select
        user_id,
        date(time_stamp_updated) as nominee_submitted_date
      from
        mf_kyc.kyc_field_validation
      where
        field_name = 22
        and field_status_agent = 2
    ),
    app_install_cte as (
      select
        user_id,
        min(created_at) as app_install_date
      from
        mf_communication.communication_user_device_mapping
      group by
        1
    ),
    withdrawal_cte as (
      select
        a.user_id,
        case
          when (
            (total_payout - total_payin) between -10
            and 10
          )
          and first_trade_date is null then 'YES'
          else 'NO'
        end as withdrawal_flag
      from
        (
          (
            select
              customer_id as user_id,
              sum(
                case
                  when fms_txn_type = 'C'
                  and fms_status = 'S' then amount
                end
              ) as total_payin,
              sum(
                case
                  when fms_txn_type = 'D'
                  and fms_status = 'S' then amount
                end
              ) as total_payout
            from
              eq_fms.fms_txn
            group by
              1
          ) a
          left join (
            select
              user_id,
              first_trade_date
            from
              analytics_team.user_wise_onboarding
          ) b on a.user_id = b.user_id
        )
    ),
    -- pratham start
    -- FnO Proof Submit Date
    fno_proof_cte as (
      select
        cast(user_id as varchar) as user_id,
        min(date(created_at)) as fno_proof_submit_dt
      from
        mf_paytmmoney.user_onboarding_journey
      where
        financial_product = 'EQUITY'
        and onboarding_step = 'PROOF_OF_INCOME'
        and status = 'VERIFIED'
      group by
        1
    ),
    -- MF First Trade Date
    -- mf_first_trade_cte as (
    --     select
    --         cast(pm_user_id as varchar) as user_id,
    --         min(date(transaction_date)) as mf_first_trade_dt
    --     from mf_transaction.mf_transaction
    --     where pm_transaction_type = 'PURCHASE'
    --       and pm_payment_status = 'PAYMENTDONE'
    --       and transaction_date is not null
    --     group by 1
    -- ),
    -- ETF SIP First Date
    etf_sip_first_cte as (
      select
        cast(client_id as varchar) as user_id,
        min(date(good_till_days_date)) as etf_sip_first_dt
      from
        eq_summary.order_summary
      where
        exch_instrument_type = 'ETF'
        and platform_name = 'system-sip'
        and traded_qty > 0
      group by
        1
    ) ,-- pratham end
    -- select * into analytics_team.ob_data_prep_temp_with_workflow_lk1 from
    
add_per_details_cte as(

select  COALESCE(a.user_id, b.user_id) AS user_id,
kyc_update_date,
add_per_details_dts,
date(case when add_per_details_dts is null then kyc_update_date else add_per_details_dts end) as add_per_details_dt
from
(
    SELECT
        CAST(user_id AS VARCHAR) AS user_id,
        MIN(updated_at::date) AS add_per_details_dts
    FROM mf_paytmmoney.user_onboarding_journey
    WHERE financial_product = 'EQUITY'
      AND onboarding_step = 'ADDITIONAL_PERSONAL_DETAILS'
    GROUP BY 1
) a
full outer join
(
    SELECT
        CAST(user_id AS VARCHAR) AS user_id,
        update_at as kyc_update_date
    FROM mf_kyc.kyc_user_details
    WHERE marital_status IS NOT NULL
) b
on a.user_id = b.user_id)


    (
      select
        a.user_id,
        a.journey,
        a.workflow_type,
        a.ob_source,
        a.signup_platform,
        a.signup_date,
        signup_week,
        signup_month,
        optin_dt,
        plan_selected_dt,
        bank_add_request_dt,
        tnc_accepted_dt,
        segment_select_dt,
        apd.add_per_details_dt,
        aof_verified_dt,
        esign_dt,
        pan_uploads_dt,
        photo_submitted_dt,
        sign_submitted_dt,
        case
          when least(
            coalesce(d.first_trade_date, k.first_mf_transacted),
            coalesce(k.first_mf_transacted, d.first_trade_date)
          ) is null then null
          else least(
            coalesce(d.first_trade_date, k.first_mf_transacted),
            coalesce(k.first_mf_transacted, d.first_trade_date)
          )
        end as any_product_first_trade,
        first_trade_date,
        eq_first_trade_date,
        fo_segment_select_dt,
        fo_readiness_date,
        fo_first_trade_date,
        mtf_segment_select_dt,
        mtf_readiness_date,
        mtf_first_trade_date,
        pan_created_date,
        aadhar_validation_date,
        all_docs_submit_date,
        all_docs_verified_date,
        readiness_date,
        funds_add_date,
        first_mf_transacted,
        email_verified_dt,
        mobile_verified_dt,
        nominee_submitted_date,
        first_sip_date,
        first_lumpsum_date,
        cast(app_install_date as date) as app_install_date,
        withdrawal_flag --pratham start
,
        fno_proof_submit_dt -- , mf_first_trade_dt
,
        etf_sip_first_dt --pratham end
,
        (
          CURRENT_TIMESTAMP + INTERVAL '5 hours 30 minutes'
        ) as updated_at -- into     analytics_team.ob_data_prep_temp_with_workflow
      from
        platformcte as a
        left join user_onboarding_journey_cte as b on a.user_id = b.user_id
        left join kyc_user_documents_cte as c on a.user_id = c.user_id
        left join first_trade as d on a.user_id = d.user_id
        left join pan_cr as e on a.user_id = e.user_id
        left join aadhar_val as f on a.user_id = f.user_id
        left join all_doc_final as g on a.user_id = g.user_id
        left join all_doc_verified_final as h on a.user_id = h.user_id
        left join ir_cte as i on a.user_id = i.user_id
        left join funds_added as j on a.user_id = j.user_id
        left join first_mf_cte as k on a.user_id = k.user_id
        left join kyc_email as l on a.user_id = l.user_id
        left join kyc_mobile as m on a.user_id = m.user_id
        left join nominee_cte as n on a.user_id = n.user_id
        left join app_install_cte as o on a.user_id = o.user_id
        left join withdrawal_cte as p on a.user_id = p.user_id -- pratham start
        left join fno_proof_cte as q on a.user_id = q.user_id --                              left join
        --  mf_first_trade_cte          as r
        --                              on a.user_id = r.user_id
        left join etf_sip_first_cte as s on a.user_id = s.user_id
        
        left join add_per_details_cte as apd on a.user_id = apd.user_id
    )
    
    
  
  ;
  COMMIT

  TRUNCATE TABLE analytics_team.ob_data_prep_temp_with_workflow_lk1;
  -- truncate auto-commits, no COMMIT needed

  INSERT INTO analytics_team.ob_data_prep_temp_with_workflow_lk1
  SELECT * FROM analytics_team.ob_data_prep_temp_with_workflow_lk1_stg;
  COMMIT

  SELECT COUNT(*) INTO v_rows_after
  FROM analytics_team.ob_data_prep_temp_with_workflow_lk1;

  SELECT MAX(updated_at) INTO v_data_as_of
  FROM analytics_team.ob_data_prep_temp_with_workflow_lk1;

  UPDATE analytics_team.prt_lk1_job_log
  SET
    status        = 'SUCCESS',
    ended_at      = GETDATE(),
    duration_secs = DATEDIFF(second, started_at, GETDATE()),
    rows_after    = v_rows_after,
    rows_diff     = v_rows_after - v_rows_before,
    rows_diff_pct = ROUND(((v_rows_after - v_rows_before) * 100.0) / NULLIF(v_rows_before, 0), 2),
    data_as_of    = v_data_as_of
  WHERE run_id = v_run_id;
  COMMIT

EXCEPTION WHEN OTHERS THEN
  GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
  UPDATE analytics_team.prt_lk1_job_log
  SET
    status        = 'FAILED',
    ended_at      = GETDATE(),
    duration_secs = DATEDIFF(second, started_at, GETDATE()),
    error_msg     = v_err
  WHERE run_id = v_run_id;
  COMMIT
  RAISE;
END;
$$ LANGUAGE plpgsql;
