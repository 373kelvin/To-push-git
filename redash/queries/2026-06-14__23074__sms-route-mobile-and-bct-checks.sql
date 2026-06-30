-- Redash query export
-- id: 23074
-- name: sms route mobile and bct checks
-- created_at: 2026-06-14T01:28:35.144Z
-- updated_at: 2026-06-14T01:28:49.883Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select distinct submit_date::date , count(*) from  analytics_team.sms_recon_data_routemobile_bct

group by 1  order by 1 

select * from  analytics_team.sms_recon_data_routemobile_bct   limit 1000


DELETE FROM truncate table  analytics_team.sms_recon_data_routemobile_bct
WHERE submit_date::date >= '2026-02-01'
AND submit_date::date < '2026-03-01';
