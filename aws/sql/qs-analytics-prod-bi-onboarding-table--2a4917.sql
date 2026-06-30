-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-Onboarding_Table
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-Onboarding_Table
-- fetched_at: 2026-06-30 04:44:11
--
INSERT INTO analytics_team.user_wise_onboarding_temp
SELECT b.mobile_number,
       a.user_id,
       b.login_date,
       a.opt_in_date,
       F.IR_initiation_date,
       G.All_docs_submitted,
       H.All_docs_verfied,
       c.IR_ready,
       J.esign_date,
       E.funds_add_date,
       d.first_trade_date,
       CASE
           WHEN k.source IS NULL THEN 'MAIN'
           ELSE k.source
       END AS SOURCE
FROM
  (SELECT DISTINCT user_id,
                   logging_date AS opt_in_date
   FROM
     (SELECT user_id,
             (CASE
                  WHEN old_subscription_user IS NOT NULL THEN PRODUCT_OPTED_IN_date
                  ELSE new_subscription_user
              END) AS logging_date
      FROM
        (SELECT user_id,
                min(CASE
                        WHEN created_at IS NOT NULL
                             AND remarks1 LIKE ('%SUBSCRIPTION_FEE_STEP_DB_MIGRATION%') THEN created_at
                    END) AS old_subscription_user,
                min(CASE
                        WHEN created_at IS NOT NULL
                             AND onboarding_step = 'SUBSCRIPTION_FEE' THEN created_at
                    END) AS new_subscription_user,
                min(CASE
                        WHEN created_at IS NOT NULL
                             AND onboarding_step = 'PRODUCT_OPTED_IN' THEN created_at
                    END) AS PRODUCT_OPTED_IN_date
         FROM
           (SELECT user_id,
                   onboarding_step,
                   (created_at) AS created_at,
                   remarks AS remarks1
            FROM mf_paytmmoney.user_onboarding_journey
            WHERE financial_product = 'EQUITY'
              AND sub_product IN('ALL',
                                 'CASH')
              AND onboarding_step IN ('PRODUCT_OPTED_IN',
                                      'SUBSCRIPTION_FEE') ) a
         GROUP BY user_id) a) a
   WHERE logging_date IS NOT NULL ) a
LEFT JOIN
  (SELECT user_id,
          mobile_number,
          min((created_At)) AS login_date
   FROM mf_paytmmoney.user_profiles
   GROUP BY user_id,
            mobile_number) b ON a.user_id = b.user_id
LEFT JOIN
  (SELECT user_id,
          min((readiness_date)) AS IR_ready
   FROM mf_paytmmoney.ir_users
   WHERE financial_product = 'EQUITY'
     AND status <> 'PENDING'
     AND sub_product = 'CASH'
   GROUP BY user_id)c 
        ON a.user_id = c.user_id
LEFT JOIN
  (SELECT client_id,
          min((good_till_days_date)) AS first_trade_date
   FROM eq_summary.ORDER_SUMMARY
   WHERE traded_qty > 0
   GROUP BY client_id) d ON a.user_id = d.client_id
LEFT JOIN
  (SELECT customer_id AS user_id,
          min((created_at)) AS funds_add_date
   FROM eq_fms.fms_txn
   WHERE fms_txn_type = 'C'
     AND payment_status = 'S'
   GROUP BY customer_id) E ON a.user_id = E.user_id
LEFT JOIN
  (SELECT a.user_id,
          (CASE
               WHEN IR_Initiation_date IS NULL THEN tnc_date
               ELSE IR_Initiation_date
           END) AS IR_initiation_date
   FROM
     (SELECT a.user_id,
             (a.IR_Initiation_date) AS IR_Initiation_date,
             b.Tnc_date
      FROM
        (SELECT user_id,
                (CASE
                     WHEN pan_entered_date > equity_date THEN pan_entered_date
                 END) AS IR_Initiation_date
         FROM
           (SELECT a.user_id,
                   a.onboarding_step,
                   a.logging_date AS equity_date,
                   b.created_at AS pan_entered_date
            FROM
              (SELECT *
               FROM
                 (SELECT user_id,
                         onboarding_step,
                         min(created_at) AS logging_date
                  FROM mf_paytmmoney.user_onboarding_journey
                  WHERE financial_product = 'EQUITY'
                    AND sub_product IN('ALL',
                                       'CASH')
                    AND onboarding_step IN ('PRODUCT_OPTED_IN')
                    AND status IN ('SUBMITTED ',
                                   'REJECTED',
                                   'L1_VERIFIED',
                                   'IN_VERIFICATION',
                                   'VERIFIED')
                  GROUP BY user_id,
                           onboarding_step) a
               ORDER BY logging_date DESC) a
            LEFT JOIN mf_kyc.kyc_user_thirdparty_verification b ON a.user_id = b.user_id) a) a
      LEFT JOIN
        (SELECT user_id,
                min((created_at)) AS Tnc_date
         FROM mf_paytmmoney.user_onboarding_journey
         WHERE financial_product = 'EQUITY'
           AND sub_product IN('ALL',
                              'CASH')
           AND onboarding_step IN ('TNC_ACCEPTED')--and status in ('SUBMITTED ','REJECTED','L1_VERIFIED','IN_VERIFICATION','VERIFIED')

         GROUP BY user_id) b ON a.user_id = b.user_id) a) F ON a.user_id = F.user_id
LEFT JOIN
  (SELECT user_id,
          logging_date AS All_docs_submitted
   FROM
     (SELECT user_id,
             max((created_at)) AS logging_date,
             count(distinct(onboarding_step)) AS ob
      FROM mf_paytmmoney.user_onboarding_journey
      WHERE financial_product = 'EQUITY'
        AND status IN ('SUBMITTED ',
                       'REJECTED',
                       'L1_VERIFIED',
                       'IN_VERIFICATION',
                       'VERIFIED')
        AND onboarding_step IN ('SIGNATURE',
                                'BANK_PROOF',
                                'ADDITIONAL_PERSONAL_DETAILS',
                                'KYC_MOBILE',
                                'KYC_EMAIL',
                                'PHOTOGRAPH')
      GROUP BY user_id) a
   WHERE ob >= 6 ) G ON a.user_id = G.user_id
LEFT JOIN
  (SELECT user_id,
          logging_date AS All_docs_verfied
   FROM
     (SELECT user_id,
             max((created_at)) AS logging_date,
             count(distinct(onboarding_step)) AS ob
      FROM mf_paytmmoney.user_onboarding_journey
      WHERE financial_product = 'EQUITY'
        AND status IN ('VERIFIED')
        AND onboarding_step IN ('SIGNATURE',
                                'BANK_PROOF',
                                'ADDITIONAL_PERSONAL_DETAILS',
                                'KYC_MOBILE',
                                'KYC_EMAIL',
                                'PHOTOGRAPH')
      GROUP BY user_id) a
   WHERE ob >= 6 ) H ON a.user_id = H.user_id
LEFT JOIN
  (select user_id,updated_at as esign_date from 
(select user_id,updated_at,onboarding_step as onboarding_step_2,lead(onboarding_step,1) over(partition by user_id order by onboarding_step desc) as onboarding_step_1 from 
(SELECT user_id,
          updated_at,onboarding_step
   FROM mf_paytmmoney.user_onboarding_journey
   WHERE financial_product = 'EQUITY'
     AND sub_product = 'CASH'
     AND status = 'VERIFIED'
     and (onboarding_step = 'E_SIGN' or onboarding_step = 'KYC_FORM_ESIGN')
   order by 1,3,2))
where onboarding_step_2='KYC_FORM_ESIGN' and onboarding_step_1='E_SIGN') J ON a.user_id = J.user_id
LEFT JOIN
  (SELECT customer_id AS user_id,
          SOURCE
   FROM subscription.customer_plan
   WHERE plan_status != 'CANCELLED'
   GROUP BY 1,
            2) K ON a.user_id = K.user_id
WHERE b.user_id IS NOT NULL;


INSERT INTO analytics_team.user_wise_onboarding
SELECT stage.mobile_number,
       stage.user_id,
       stage.login_date,
       stage.opt_in_date,
       stage.IR_initiation_date,
       stage.All_docs_submitted,
       stage.All_docs_verfied,
       stage.IR_ready,
       stage.esign_date,
       stage.funds_add_date,
       stage.first_trade_date,
       stage.source
FROM analytics_team.user_wise_onboarding_temp AS stage
LEFT JOIN analytics_team.user_wise_onboarding AS target ON stage.user_id = target.user_id
WHERE target.user_id IS NULL;


UPDATE analytics_team.user_wise_onboarding
SET mobile_number = T2.mobile_number,
    IR_initiation_date = T2.IR_initiation_date,
    All_docs_submitted = T2.All_docs_submitted,
    All_docs_verfied = T2.All_docs_verfied,
    IR_ready = T2.IR_ready,
    esign_date = T2.esign_date,
    funds_add_date = T2.funds_add_date,
    first_trade_date = T2.first_trade_date,
    SOURCE = T2.source
FROM analytics_team.user_wise_onboarding T1
JOIN
  (SELECT mobile_number,
          user_id,
          login_date,
          opt_in_date,
          IR_initiation_date,
          All_docs_submitted,
          All_docs_verfied,
          IR_ready,
          esign_date,
          funds_add_date,
          first_trade_date,
          SOURCE
   FROM analytics_team.user_wise_onboarding_temp) T2 ON T1.user_id = T2.user_id
WHERE (T1.IR_initiation_date != T2.IR_initiation_date
       OR T1.All_docs_submitted != T2.All_docs_submitted
       OR T1.All_docs_verfied != T2.All_docs_verfied
       OR T1.IR_ready != T2.IR_ready
       OR T1.esign_date = T2.esign_date
       OR T1.funds_add_date != T2.funds_add_date
       OR T1.first_trade_date != T2.first_trade_date
       OR T1.source != T2.source
       OR T1.IR_initiation_date IS NULL
       OR T1.All_docs_submitted IS NULL
       OR T1.All_docs_verfied IS NULL
       OR T1.IR_ready IS NULL
       OR T1.esign_date IS NULL
       OR T1.funds_add_date IS NULL
       OR T1.first_trade_date IS NULL);

TRUNCATE TABLE analytics_team.user_wise_onboarding_temp;
