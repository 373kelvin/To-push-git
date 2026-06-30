-- Redash query export
-- id: 23075
-- name: sms route mobile adjusted copy and insert after check
-- created_at: 2026-06-14T01:29:10.197Z
-- updated_at: 2026-06-14T01:29:10.197Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
COPY analytics_team.sms_recon_data_routemobile_bct
(messageid, dlr_status, month, submit_date, msgparts)
FROM 's3://pm-analytics-team/sms/Routemobile/route_less_column/pmotp-apr26-rml-adjusted.csv'
IAM_ROLE 'arn:aws:iam::656952484900:role/S3toRedshiftLoad'
FORMAT AS CSV
IGNOREHEADER 1
TIMEFORMAT 'auto'
BLANKSASNULL
EMPTYASNULL;


INSERT INTO analytics_team.sms_recon_data_routemobile
(messageid, dlr_status, submit_date, msgparts, month)
SELECT
    messageid,
    dlr_status,
    submit_date,
    msgparts,
    month
FROM analytics_team.sms_recon_data_routemobile_bct;
