-- Redash query export
-- id: 22875
-- name: sms internal valid checks
-- created_at: 2026-06-04T04:52:06.178Z
-- updated_at: 2026-06-04T04:52:06.178Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select count(*) from analytics_team.sms_recon_data_internal
--where created_at is not null
select count(distinct id) from analytics_team.sms_recon_data_raw
where created_at > '2026-05-31 23:59:59' 

DELETE FROM analytics_team.sms_recon_data_raw
WHERE created_at > '2026-05-31 23:59:59';



select distinct created_at::DATE  from analytics_team.sms_recon_data_raw

select max(created_at) from analytics_team.sms_recon_data_internal
where created_at not in ('created_at')


SELECT
    id,
    COUNT(*) AS cnt
FROM analytics_team.sms_recon_data_internal
WHERE created_at >= '2026-04-01'
  AND created_at < '2026-05-31'
GROUP BY id
HAVING COUNT(*) > 1
ORDER BY cnt DESC;
