-- Redash query export
-- id: 23077
-- name: SMS airtel check s
-- created_at: 2026-06-14T01:49:04.303Z
-- updated_at: 2026-06-14T01:49:04.303Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT DISTINCT
    TO_DATE(LEFT(requested_timestamp, 10), 'DD/MM/YYYY')
FROM analytics_team.sms_recon_data_airtel_stg


select * from  truncate table analytics_team.sms_recon_data_airtel_stg limit 1000



INSERT INTO analytics_team.sms_recon_data_airtel
SELECT * FROM analytics_team.sms_recon_data_airtel_stg;
