-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_wise_onboarding_part_1
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_wise_onboarding_part_1
-- fetched_at: 2026-06-30 04:29:55
--
Truncate TABLE analytics_team.user_wise_onboarding_temp_new;




insert into    analytics_team.user_wise_onboarding_temp_new


(SELECT 
       a.user_id as user_id,
       mobile_number as enc_mobile,
       (a.opt_in_date) as opt_in_date,
       (F.IR_initiation_date) as IR_initiation_date,
       (G.All_docs_submitted) as All_docs_submitted,
       (H.All_docs_verfied) as All_docs_verfied,
       (pan_verified_date) as pan_verified_date,
       (aadhar_varified_date) as aadhar_varified_date,
       (c.IR_ready) as IR_ready,
       (FO_IR_ready) as FO_IR_ready,
       (J.esign_date) as esign_date,
       (E.funds_add_date) as funds_add_date,  
       (d.first_trade_date) as first_trade_date,
       (d.eq_first_trade_date) as eq_first_trade_date,
       (d.fo_first_trade_date) as fo_first_trade_date,
       (z.first_mf_transacted) as first_mf_transacted,
     
       
       (CASE
           WHEN k.source IS NULL THEN 'MAIN'
           ELSE k.source
       END) AS SOURCE,
       p.onboarded_source,
       s.status,
       (CASE
           WHEN t.channel IS NULL THEN 'ORGANIC'
           ELSE t.channel
       END) AS channel
       
       
FROM
  (select user_id, min(created_at) as opt_in_date
            from   mf_paytmmoney.user_onboarding_journey
            where  financial_product = 'EQUITY'
            and    onboarding_step = 'PRODUCT_OPTED_IN'
            group by 1) a
            
            
            

LEFT JOIN
  (SELECT user_id,
          min(case when sub_product = 'CASH' then (readiness_date) end) AS IR_ready,
          min(case when sub_product = 'FO' then (readiness_date) end) AS FO_IR_ready
   FROM mf_paytmmoney.ir_users
   WHERE financial_product = 'EQUITY'
     
   group by 1) c
        ON a.user_id = c.user_id
        
        
        
        
LEFT JOIN
  (SELECT client_id,
          min((good_till_days_date)) AS first_trade_date,
          min(case when segment='E' then good_till_days_date end) as eq_first_trade_date,
          min(case when segment='D' then good_till_days_date end) as fo_first_trade_date
          
   FROM eq_summary.ORDER_SUMMARY
   WHERE traded_qty > 0
    GROUP BY client_id) d 
    ON a.user_id = d.client_id
    
    
    
    
LEFT JOIN
  (SELECT customer_id AS user_id,
          min((created_at)) AS funds_add_date
   FROM eq_fms.fms_txn
   WHERE fms_txn_type = 'C'
     AND payment_status = 'S'
   GROUP BY customer_id) E 
   ON a.user_id = E.user_id
   
   
   
   
   
   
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
         GROUP BY user_id) b ON a.user_id = b.user_id) a) F 
        ON a.user_id = F.user_id
        
        
        
        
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
   WHERE ob >= 6 ) G 
   ON a.user_id = G.user_id
   
   
   
   
   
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
   WHERE ob >= 6 ) H
   ON a.user_id = H.user_id
   
   
   
   
   
   
LEFT JOIN
  (select user_id,updated_at as esign_date from
(select user_id,updated_at,onboarding_step as onboarding_step_2,lead(onboarding_step,1) over(partition by user_id order by onboarding_step desc) as onboarding_step_1 from
(SELECT user_id,
          updated_at,onboarding_step
   FROM mf_paytmmoney.user_onboarding_journey
   WHERE financial_product = 'EQUITY'
     AND sub_product = 'CASH'
     AND status = 'VERIFIED'
     AND (onboarding_step = 'E_SIGN' or onboarding_step = 'KYC_FORM_ESIGN')
   order by 1,3,2))
where onboarding_step_2='KYC_FORM_ESIGN' and onboarding_step_1='E_SIGN') J 
ON a.user_id = J.user_id



LEFT JOIN
  (SELECT customer_id AS user_id,
          SOURCE
   FROM subscription.customer_plan
   WHERE plan_status != 'CANCELLED'
   GROUP BY 1,
            2) K 
            ON a.user_id = K.user_id





LEFT JOIN




(select  distinct user_id as user_id
      , case when enc_x_user_agent like '%"platform": "paytm%' then 'Mini'
             when enc_x_user_agent like '%"platform": "ibl%'   then 'IBL'
             else 'Main'
        end as onboarded_source
from    mf_paytmmoney.user_profiles) P
on a.user_id=p.user_id







left join
(select user_id,status from
(select user_id,status, row_number() over(partition by user_id order by updated_at desc) as rnk from
(select user_id,status, updated_at from
(select user_id,status, updated_at from mf_paytmmoney.ir_users
where financial_product='EQUITY' and sub_product='CASH' and is_active=1)
union all
(select user_id,'CRM_REVOKED' as status, updated_at
from mf_paytmmoney.ir_revoke_users where financial_product='EQUITY' and is_active=1)
))
where rnk=1
order by user_id) s
on a.user_id=s.user_id








left join
(select 
         user_id,
         channel
         
  from analytics_team.user_level_channel_new_attribution) t
on a.user_id=t.user_id





---New steps
left join
(select user_id,b.created_at as pan_verified_date
from   mf_kyc.kyc_user_thirdparty_verification as a inner join

(select enc_pan_number, created_at as created_at
 from   mf_kyc.kyc_nsdl_pan
 where  match_type = 'E') as b
 on a.enc_pan_number = b.enc_pan_number) u
 on a.user_id=u.user_id
 
 
 
 
 left join
 (SELECT user_id,time_stamp_created AS aadhar_varified_date
     
FROM   mf_kyc.kyc_field_validation
WHERE  field_name = 10
AND    verification_source IN (2, 4)) v
 on a.user_id=v.user_id
 
  
left join
(select distinct  user_id, enc_mobile_number as mobile_number from mf_paytmmoney.user_profiles) w
 on a.user_id=w.user_id
 
  
left join
 
(select   pm_user_id as user_id
      , min(transaction_date) as first_mf_transacted 
from     mf_transaction.mf_transaction
where    pm_transaction_type   = 'PURCHASE'
and      pm_payment_status     = 'PAYMENTDONE'
and transaction_date is not null
group by 1) z
 on a.user_id=z.user_id
 
 
 
WHERE a.user_id IS NOT NULL

 )
