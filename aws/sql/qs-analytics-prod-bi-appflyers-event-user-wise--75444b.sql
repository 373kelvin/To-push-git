-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-Appflyers_event_user_wise
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-Appflyers_event_user_wise
-- fetched_at: 2026-06-30 03:46:40
--
insert into analytics_team.user_wise_appflyers_data_temp
  
select a.customer_user_id as user_id,
b.media_source as first_mediasource,
a.media_source as last_mediasource,
b.event_name as first_event_name,
a.event_name as last_event_name,
b.event_time as first_event_time,
a.event_time as last_event_time
from
(select * from(select customer_user_id,media_source,event_time,event_name,row_number() over(partition by customer_user_id order by event_time desc) as rnk
from
scylla.appsflyer_push_events
where customer_user_id is not null)
where rnk =1)a
join
(select * from (select customer_user_id,media_source,event_time,event_name,row_number() over(partition by customer_user_id order by event_time ) as rnk
from
scylla.appsflyer_push_events)
where rnk =1) b
on a.customer_user_id = b.customer_user_id ;

insert into
  analytics_team.user_wise_appflyers_data
select
  stage.user_id,
  stage.first_mediasource,
  stage.last_mediasource,
  stage.first_event_name,
  stage.last_event_name,
  stage.first_event_time,
  stage.last_event_time
from
  analytics_team.user_wise_appflyers_data_temp as stage
  left join analytics_team.user_wise_appflyers_data as target on stage.user_id = target.user_id
where
  target.user_id is null;
  
update
  analytics_team.user_wise_appflyers_data
set
  last_mediasource = T2.last_mediasource,
  last_event_name = T2.last_event_name,
  last_event_time = T2.last_event_time
from
  analytics_team.user_wise_appflyers_data T1
  join (
    select
      user_id,
      first_mediasource,
      last_mediasource,
      first_event_name,
      last_event_name,
      first_event_time,
      last_event_time
    from
      analytics_team.user_wise_appflyers_data_temp
  ) T2 on T1.user_id = T2.user_id
where
  (
    T1.first_mediasource != T2.first_mediasource
    or T1.last_mediasource != T2.last_mediasource
    or T1.first_event_name != T2.first_event_name
    or T1.last_event_name != T2.last_event_name
     or T1.first_event_time != T2.first_event_time
    or T1.last_event_time!= T2.last_event_time
    or T1.first_mediasource is null
    or T1.last_mediasource is null
    or T1.first_event_name is null
    or T1.last_event_name is null
    or T1.first_event_time is null
    or T1.last_event_time is null
    
  );  
  
TRUNCATE table analytics_team.user_wise_appflyers_data_temp;
