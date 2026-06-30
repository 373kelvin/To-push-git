-- Redash query export
-- id: 22768
-- name: SMS recon Internal ingestion ( PIPE CSV )
-- created_at: 2026-05-26T22:42:57.012Z
-- updated_at: 2026-05-26T22:42:57.012Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- parameters: s3_uri_pipe_file
DROP TABLE IF EXISTS analytics_team.sms_recon_data_raw;

CREATE TABLE analytics_team.sms_recon_data_raw (
    id VARCHAR(100),
    msg_uuid VARCHAR(100),
    created_at VARCHAR(100),
    updated_at VARCHAR(100),
    identifier VARCHAR(255),
    hash_identifier VARCHAR(255),
    status VARCHAR(50),
    delivery_ref_no VARCHAR(100),
    delivery_provider VARCHAR(100),
    delivery_channel VARCHAR(50),
    delivery_provider_response VARCHAR(65535),
    delivery_provider_header VARCHAR(65535),
    template_name VARCHAR(255),
    template_version VARCHAR(50),
    placeholder_data VARCHAR(65535),
    requested_by VARCHAR(100),
    user_id VARCHAR(100),
    message_length VARCHAR(50),
    process_name VARCHAR(100)
);

--STEP 2
COPY analytics_team.sms_recon_data_raw
FROM '{{ s3_uri_pipe_file }}'
IAM_ROLE 'arn:aws:iam::656952484900:role/S3toRedshiftLoad'
DELIMITER '|'
IGNOREHEADER 1
ACCEPTINVCHARS
TRUNCATECOLUMNS
BLANKSASNULL
EMPTYASNULL;
