-- Redash query export
-- id: 23422
-- name: last stage of user (prt )
-- created_at: 2026-06-28T10:52:44.347Z
-- updated_at: 2026-06-28T11:01:35.659Z
-- tags: (none)
-- categories: funnel, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: Start_date, End_date, Last Completed Step
WITH singup_tracker AS (
    SELECT DISTINCT
        user_id,
        DATE(created_at) AS dt
    FROM mf_paytmmoney.user_profiles 
),

kyc_mobile AS (
    SELECT DISTINCT
        user_id,
        DATE(time_stamp_created) AS dt
    FROM mf_kyc.kyc_field_validation
    WHERE field_name = 4
      AND field_status_agent = 2
),

kyc_email AS (
    SELECT DISTINCT
        user_id,
        DATE(time_stamp_created) AS dt
    FROM mf_kyc.kyc_field_validation
    WHERE field_name = 1
      AND field_status_agent = 2
),

pan_cr AS (
    SELECT DISTINCT
        user_id,
        DATE(created_at) AS dt
    FROM mf_kyc.kyc_user_thirdparty_verification
),

add_per_details AS (
    SELECT DISTINCT
        user_id,
        DATE(created_at) AS dt
    FROM mf_paytmmoney.user_onboarding_journey 
    WHERE financial_product = 'EQUITY'
      AND onboarding_step = 'ADDITIONAL_PERSONAL_DETAILS'
),

sign_submitted AS (
    SELECT DISTINCT
        user_id,
        DATE(created_at) AS dt
    FROM mf_kyc.kyc_user_documents
    WHERE doc_code_value = 6
),

bank_add_requested AS (
    SELECT DISTINCT
        user_id,
        DATE(created_at) AS dt
    FROM mf_paytmmoney.user_onboarding_journey 
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'ALL'
      AND onboarding_step = 'BANK'
),

aadhar_val AS (
    SELECT DISTINCT
        user_id,
        DATE(time_stamp_created) AS dt
    FROM mf_kyc.kyc_field_validation
    WHERE field_name = 10
      AND verification_source IN (2,4)
),

pan_uploaded AS (
    SELECT DISTINCT
        user_id,
        DATE(created_at) AS dt
    FROM mf_kyc.kyc_user_documents
    WHERE doc_code_value = 2
),

photo_submitted AS (
    SELECT DISTINCT
        user_id,
        DATE(created_at) AS dt
    FROM mf_kyc.kyc_user_documents
    WHERE doc_code_value = 1
),

segment_selected AS (
    SELECT DISTINCT
        user_id,
        DATE(created_at) AS dt
    FROM mf_paytmmoney.user_onboarding_journey 
    WHERE financial_product = 'EQUITY'
      AND onboarding_step = 'SEGMENT_SELECTED'
      AND sub_product <> 'MTF'
),

tnc_accepted AS (
    SELECT DISTINCT
        user_id,
        DATE(created_at) AS dt
    FROM mf_paytmmoney.user_onboarding_journey 
    WHERE financial_product = 'EQUITY'
      AND onboarding_step = 'TNC_ACCEPTED'
),

all_doc AS (
    SELECT
        user_id,
        fo,
        MAX(ob.created_at) AS all_docs_submit_date,
        COUNT(DISTINCT onboarding_step) AS total_steps_done
    FROM mf_paytmmoney.user_onboarding_journey ob
    LEFT JOIN (
        SELECT user_id AS cust_id, 1 AS fo
        FROM mf_paytmmoney.user_onboarding_journey
        WHERE financial_product = 'EQUITY'
          AND sub_product = 'FO'
          AND onboarding_step = 'SEGMENT_SELECTED'
          AND is_active = 1
    ) fo_tbl
    ON ob.user_id = fo_tbl.cust_id
    WHERE financial_product = 'EQUITY'
      AND sub_product <> 'MTF'
      AND onboarding_step IN (
        'KYC','BANK_PROOF','PHOTOGRAPH','SIGNATURE','NOMINEE_EQUITY',
        'ADDITIONAL_PERSONAL_DETAILS','KYC_EMAIL','KYC_MOBILE','BANK',
        'TNC_ACCEPTED','SEGMENT_SELECTED','PROOF_OF_INCOME'
      )
    GROUP BY user_id, fo
    HAVING total_steps_done >= (11 + NVL(fo,0))
),

all_doc_final AS (
    SELECT
        user_id,
        all_docs_submit_date::date AS dt
    FROM all_doc
),

all_doc_verified AS (
    SELECT
        user_id,
        fo,
        MAX(ob.created_at) AS all_docs_submit_date,
        COUNT(DISTINCT onboarding_step) AS total_steps_done
    FROM mf_paytmmoney.user_onboarding_journey ob
    LEFT JOIN (
        SELECT user_id AS cust_id, 1 AS fo
        FROM mf_paytmmoney.user_onboarding_journey
        WHERE financial_product = 'EQUITY'
          AND sub_product = 'FO'
          AND onboarding_step = 'SEGMENT_SELECTED'
          AND is_active = 1
    ) fo_tbl
    ON ob.user_id = fo_tbl.cust_id
    WHERE financial_product = 'EQUITY'
      AND sub_product <> 'MTF'
      AND onboarding_step IN (
        'KYC','BANK_PROOF','PHOTOGRAPH','SIGNATURE','NOMINEE_EQUITY',
        'ADDITIONAL_PERSONAL_DETAILS','KYC_EMAIL','KYC_MOBILE','BANK',
        'TNC_ACCEPTED','SEGMENT_SELECTED','PROOF_OF_INCOME'
      )
      AND status = 'VERIFIED'
    GROUP BY user_id, fo
    HAVING total_steps_done >= (11 + NVL(fo,0))
),

all_doc_verified_final AS (
    SELECT
        user_id,
        all_docs_submit_date::date AS dt
    FROM all_doc_verified
),

aof_verified AS (
    SELECT DISTINCT
        user_id,
        DATE(created_at) AS dt
    FROM mf_paytmmoney.user_onboarding_journey 
    WHERE financial_product = 'EQUITY'
      AND onboarding_step = 'AOF_GENERATED'
      AND status = 'VERIFIED'
),

esigns AS (
    SELECT DISTINCT
        user_id,
        DATE(updated_at) AS dt
    FROM mf_paytmmoney.user_onboarding_journey 
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'CASH'
      AND onboarding_step = 'E_SIGN'
      AND status = 'VERIFIED'
),

ir AS (
    SELECT 
        user_id,
        MIN(DATE(readiness_date)) AS dt
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'CASH'
      AND readiness_date IS NOT NULL
    GROUP BY user_id
),

funds_added AS (
    SELECT
        CAST(customer_id AS VARCHAR) AS user_id,
        MIN(created_at)::date AS dt
    FROM eq_fms.fms_txn
    WHERE fms_txn_type = 'C'
      AND payment_status = 'S'
    GROUP BY customer_id
),

first_trade AS (
    SELECT
        client_id AS user_id,
        MIN(DATE(good_till_days_date)) AS dt
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
    GROUP BY client_id
),

all_steps AS (

SELECT CAST(user_id AS VARCHAR) AS user_id, '1.signup' AS step, dt, 1 AS step_no FROM singup_tracker
UNION ALL
SELECT CAST(user_id AS VARCHAR), '2.mobile_kyc', dt, 2 FROM kyc_mobile
UNION ALL
SELECT CAST(user_id AS VARCHAR), '3.email_kyc', dt, 3 FROM kyc_email
UNION ALL
SELECT CAST(user_id AS VARCHAR), '4.pan_created', dt, 4 FROM pan_cr
UNION ALL
SELECT CAST(user_id AS VARCHAR), '5.additional_personal_details', dt, 5 FROM add_per_details
UNION ALL
SELECT CAST(user_id AS VARCHAR), '6.bank_add_requested', dt, 6 FROM bank_add_requested
UNION ALL
SELECT CAST(user_id AS VARCHAR), '7.aadhar_validated', dt, 7 FROM aadhar_val
UNION ALL
SELECT CAST(user_id AS VARCHAR), '8.photo_submitted', dt, 8 FROM photo_submitted
UNION ALL
SELECT CAST(user_id AS VARCHAR), '9.signature_submitted', dt, 9 FROM sign_submitted
UNION ALL
SELECT CAST(user_id AS VARCHAR), '10.segment_selected', dt, 10 FROM segment_selected
UNION ALL
SELECT CAST(user_id AS VARCHAR), '11.tnc_accepted', dt, 11 FROM tnc_accepted
UNION ALL
SELECT CAST(user_id AS VARCHAR), '12.all_docs_submitted', dt, 12 FROM all_doc_final
UNION ALL
SELECT CAST(user_id AS VARCHAR), '13.all_docs_verified', dt, 13 FROM all_doc_verified_final
UNION ALL
SELECT CAST(user_id AS VARCHAR), '14.aof_verified', dt, 14 FROM aof_verified
UNION ALL
SELECT CAST(user_id AS VARCHAR), '15.esign_completed', dt, 15 FROM esigns
UNION ALL
SELECT CAST(user_id AS VARCHAR), '16.funds_added', dt, 16 FROM funds_added
UNION ALL
SELECT CAST(user_id AS VARCHAR), '17.ir_ready', dt, 17 FROM ir

),

last_step AS (
SELECT
    user_id,
    step,
    dt,
    step_no,
    ROW_NUMBER() OVER (
        PARTITION BY user_id
        ORDER BY step_no DESC
    ) AS rn
FROM all_steps
WHERE dt IS NOT NULL
)

SELECT
    a.user_id,
    a.step AS last_completed_step,
    s.signup_date,
    a.dt AS last_completed_step_date,
    b.last_visit,
    case when m.user_id is not null then 'Y' else 'N' end as app_downloaded,
    case when intent.user_id is not null then 'mf' else 'eq' end as intent,
    onboarded_source,
    add.state,
    FNO_ir_ready,
    et.first_trade_date,
    et.last_trade_date
    
FROM last_step a

LEFT JOIN (
    SELECT 
        user_id,
        MAX(DATE(created_at)) AS last_visit
    FROM pf_analytics.user_activity_track
    GROUP BY user_id
) b
ON a.user_id = b.user_id

LEFT JOIN (
    SELECT 
        user_id,
        dt AS signup_date
    FROM singup_tracker
) s
ON a.user_id = s.user_id

LEFT JOIN

(select distinct user_id
from mf_communication.communication_user_device_mapping) as m on a.user_id = m.user_id
left join (SELECT DISTINCT user_id,
    CASE 
        WHEN remarks LIKE '%"platform":"paytm%' THEN 'MINI'
        ELSE 'MAIN' 
    END AS onboarded_source
FROM mf_paytmmoney.user_onboarding_journey
WHERE financial_product = 'EQUITY' 
  AND onboarding_step = 'PRODUCT_OPTED_IN') as n on a.user_id = n.user_id
  
LEFT JOIN analytics_team.ever_traded_users_behavoiour4 et
ON a.user_id = et.user_id
  
 left join
(select user_id, enc_state as state from mf_kyc.kyc_addresses where type = 1) as add on a.user_id = add.user_id 
left join (select user_id from mf_paytmmoney.user_onboarding_workflow_mapping where intent = 1) as intent on a.user_id = intent.user_id
LEFT JOIN
(select user_id::varchar,
        min(readiness_date) as FNO_ir_ready
from mf_paytmmoney.ir_users
where financial_product ='EQUITY' and sub_product = 'FO' and status = 'ACTIVE'
AND readiness_date is not null
group by 1) as fo
on a.user_id=fo.user_id
WHERE a.rn = 1
AND a.user_id NOT IN (
    SELECT DISTINCT client_id
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
)
AND a.dt BETWEEN '{{Start_date}}' AND '{{End_date}}'
AND a.step IN ({{Last Completed Step}}) -- esign_completed,funds_added
ORDER BY a.dt DESC, a.step
