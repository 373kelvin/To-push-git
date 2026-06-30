-- Redash query export
-- id: 23076
-- name: SMS AIRTEL COPY FROM AWS
-- created_at: 2026-06-14T01:48:17.479Z
-- updated_at: 2026-06-14T01:48:36.109Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
COPY analytics_team.sms_recon_data_airtel_stg (
    msisdn,
    requested_timestamp,
    message_id,
    sender_id,
    message_type,
    template_id,
    message_content,
    message_status,
    delivered_timestamp,
    error_code,
    error_description,
    campaign_id,
    campaign_name,
    time_of_creation,
    credits_used,
    message_request_id
)
FROM 's3://pm-analytics-team/sms/feb26p1.csv'
IAM_ROLE 'arn:aws:iam::656952484900:role/S3toRedshiftLoad'
FORMAT AS CSV
IGNOREHEADER 1
EMPTYASNULL
BLANKSASNULL
TIMEFORMAT 'auto'
REGION 'ap-south-1' ;
