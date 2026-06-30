-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-M0_Activation_for_central_team
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-M0_Activation_for_central_team
-- fetched_at: 2026-06-30 04:02:38
--
truncate table analytics_team.temp_ir_base_with_pii_data;

insert into analytics_team.temp_ir_base_with_pii_data
select   distinct a.user_id, a.ir_date, a.mnth
       , isnull(b.age_range, 'NA') as age_range, isnull(b.gender, 'NA') as gender
       , isnull(c.channel, 'NA') as channel
       , isnull(d.app_version, 'NA') as app_version
       , isnull(e.enc_city, 'NA') as enc_city, isnull(e.enc_state, 'NA') as enc_state
       , isnull(f.enc_bank_name, 'NA') as enc_bank_name
       , isnull(g.platform, 'NA') as platform
       , isnull(h.income_range, 'NA') as income_range
       , isnull(h.trading_exp, 'NA') as trading_exp
       , isnull(i.kra_type, 'NA') as kra_type
       
-- into     analytics_team.temp_ir_base_with_pii_data

from  (select distinct user_id, readiness_date::date as ir_date, to_char(ir_date, 'yyyy-mm') as mnth
       from   mf_paytmmoney.ir_users
       where  financial_product = 'EQUITY'
       and    sub_product = 'CASH'
       and    readiness_date is not null               ) as a
                                                         left join
      (select user_id, gender
            , floor(datediff(day, dob, current_date) / 365.25) as age
            , case when age <= 25 then '_<25'
                   when age <= 30 then '_25-30'
                   when age <= 40 then '_30-40'
                   when age <= 50 then '_40-50'
                   when age <= 60 then '_50-60'
                   when age >  60 then '_>60'
                   end as age_range
       from   analytics_team.user_dob_gender_details   ) as b
                                                         on a.user_id = b.user_id
                                                         left join
       analytics_team.user_level_channel_new_attribution as c
                                                         on a.user_id = c.user_id
                                                         left join
      (select   user_id
              , date(created_at) as signup_date
              , JSON_EXTRACT_PATH_TEXT(enc_x_user_agent, 'app_version') as app_version
       from     mf_paytmmoney.user_profiles            ) as d
                                                         on a.user_id = d.user_id
                                                         left join
      (select   user_id, enc_city, enc_state
       from     mf_kyc.kyc_addresses
       where    type = 1                               ) as e
                                                         on a.user_id = e.user_id
                                                         left join
      (select  user_id, enc_bank_name, row_number() over (partition by user_id order by id desc) as rn
       from    mf_paytmmoney.bank_account_info
       where   is_equity_default = 1
       qualify rn = 1                                  ) as f
                                                         on a.user_id = f.user_id
                                                         left join
       analytics_team.ir_user_platform_info              as g
                                                         on a.user_id = g.user_id
                                                         left join
      (select distinct user_id
            , case when income_range = 1 then '< 1L'
                   when income_range = 2 then '1L-5L'
                   when income_range = 3 then '5L-10L'
                   when income_range = 4 then '10L-25L'
                   when income_range = 5 then '25L-1crore'
                   when income_range = 6 then '>1crore'
                   else 'NA'
                   end as income_range
            , case when trading_exp = 1 then 'No experience'
                   when trading_exp = 2 then '0-5 experience'
                   when trading_exp = 3 then '>5 year experience'
                   else 'NA'
                   end as trading_exp
       from   mf_kyc.kyc_user_details                   ) as h
                                                          on a.user_id = h.user_id
                                                          left join
      (select user_id
            , case when cvl_actual_status like '%KN'  then 'KRA Verified' 
                   when cvl_actual_status IN ('KND', 'RKND', 'HKND') then 'New to KRA' 
                   else 'Existing to KRA'
                   end as kra_type
            , row_number() over (partition by user_id order by created_at desc) as rn
       from   mf_kyc.cvl_data_log
       where  log_type = 'ESIGN_CHECK'
       qualify rn = 1                                   ) as i
                                                          on a.user_id = i.user_id
