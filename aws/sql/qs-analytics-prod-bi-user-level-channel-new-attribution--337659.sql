-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_level_channel_New_Attribution
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_level_channel_New_Attribution
-- fetched_at: 2026-06-30 04:28:24
--
WITH referral_channel AS (
    SELECT 
        user_id,
        CASE referred_by_type
            WHEN 'AFFILIATE' THEN 'Affiliate'
            WHEN 'AGM' THEN 'Other'
            WHEN 'MF_OFFDECK' THEN 'Paytm'
            WHEN 'MF_ONDECK' THEN 'Paytm'
            WHEN 'SOC_MAIN' THEN 'Social'
            WHEN 'EMPLOYEE_OFFER' THEN 'Other'
            WHEN 'P4B' THEN 'P4B'
            WHEN 'PAYTM_MAIN' THEN 'Organic'
            WHEN 'SUPERTHIN' THEN 'Paytm'
            WHEN 'ADVANTAGE_CLUB' THEN 'Paytm'
            WHEN 'CUSTOMER' THEN 'R&E'
            WHEN 'OFFDECK' THEN 'Paytm'
            WHEN 'AGENT' THEN 'Paytm'
            WHEN 'P4B_MAIN' THEN 'P4B'
            WHEN 'PMLWEBSITE' THEN 'Other'
            WHEN 'MINI' THEN 'Paytm'
            WHEN 'MINI_CUSTOMER' THEN 'R&E'
            WHEN '#N/A' THEN 'Not_Tagged_in_RI'
            WHEN 'PUSH_UG' THEN 'Paytm'
            WHEN 'OFFEDECK' THEN 'Paytm'
            WHEN 'APP_SEARCH' THEN 'Paytm'
            WHEN 'ONDECK' THEN 'Paytm'
            WHEN 'USER' THEN 'Paytm'
            ELSE 'Not_Tagged_in_RI'
        END AS channel,
        (Case when channel='Paytm' and  date(attribution_time)>='2025-09-20' then referred_by 
              when channel='Paytm' and  date(attribution_time)<'2025-09-20' then 'NA_paytm'
              else channel end) as sub_channel1,
        (case when channel='Paytm' and sub_channel1 in ('Paytm','Direct','organic') then 'Paytm_Direct' 
             when channel='Paytm' and sub_channel1 not in ('CCBP','RU','UPI','Paytm_Direct','NA_paytm','Paytm','Direct','organic') then 'Paytm_other'
         else sub_channel1 end)  as sub_channel
              
    FROM mf_paytmmoney.referral_info
)

select a.user_id::varchar, 
COALESCE(channel,'NOP') as channel, 
COALESCE(sub_channel,'NOP') as sub_channel 

from 
(select distinct user_id::varchar as user_id from mf_paytmmoney.user_profiles) a
left join 
(select user_id::varchar as user_id, channel,sub_channel  from referral_channel) b
on a.user_id=b.user_id
