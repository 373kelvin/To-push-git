-- Redash query export
-- id: 22829
-- name: New Query
-- created_at: 2026-06-01T05:18:04.886Z
-- updated_at: 2026-06-01T13:20:38.610Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- parameters: s3_uri
-- DROP TABLE IF EXISTS analytics_team.sms_recon_data_routemobile_prt;
-- CREATE TABLE analytics_team.sms_recon_data_routemobile_prt (
--     messageid       VARCHAR(100),
--     submit_date     VARCHAR(100),
--     dlr_status      VARCHAR(50),
--     msgparts        VARCHAR(50),
--     month           VARCHAR(7)
-- );

-- STEP 2
COPY analytics_team.sms_recon_data_routemobile_prt
FROM '{{ s3_uri }}'
IAM_ROLE 'arn:aws:iam::656952484900:role/S3toRedshiftLoad'
DELIMITER ','
IGNOREHEADER 1
CSV
ACCEPTINVCHARS
TRUNCATECOLUMNS
BLANKSASNULL
EMPTYASNULL
--MAXERROR 100000;
