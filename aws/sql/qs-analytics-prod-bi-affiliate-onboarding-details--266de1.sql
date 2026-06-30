-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-affiliate_onboarding_details
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-affiliate_onboarding_details
-- fetched_at: 2026-06-30 04:47:12
--
insert into analytics_team.affiliate_onboarded_details
select a.affiliate_code,lower(rm_email_id) as rm_email_id,tl_name from
(select affiliate_code,rm_email_id from mf_paytmmoney.affiliate_details
where  date(created_at) = date(getdate())
      and rm_email_id not like '%gmail.com%'
      and rm_email_id not like '%niranjan%'
      and rm_email_id not like '%yogitha%') a
left join
(select  email_id,tl_name from  analytics_team.rm_tl_details
where to_char(date(month),'yyyy-mm')=to_char(date(getdate()),'yyyy-mm')) b
on lower(a.rm_email_id)=lower(b.email_id)
