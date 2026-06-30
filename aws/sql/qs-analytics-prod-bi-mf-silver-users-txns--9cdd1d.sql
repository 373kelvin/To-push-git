-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_silver_users_txns
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_silver_users_txns
-- fetched_at: 2026-06-30 04:18:06
--
TRUNCATE TABLE analytics_silver.mf_silver_users_txns;
INSERT INTO analytics_silver.mf_silver_users_txns AS (
SELECT
    t.pm_transaction_id,
    t.pm_user_id,
    DATE(t.transaction_date) AS txn_date,

    -- raw (dashboard filters)
    t.sip_frequency,
    t.pm_transaction_type,
    t.pm_investment_type,
    t.pm_payment_status,
    t.pm_transaction_status,
    t.remarks,
    LOWER(JSON_EXTRACT_PATH_TEXT(t.x_created_user_agent, 'platform')) AS platform_raw,

    -- -------------------------------------------------------------------------
    -- 1) investment_type_dashboard  (PDF: "Investment Type")
    -- -------------------------------------------------------------------------
    CASE
        WHEN t.pm_transaction_type = 'PURCHASE'
             AND COALESCE(t.pm_investment_type, '') = 'LUMPSUM'
            THEN 'LUMPSUM'

        WHEN t.pm_transaction_type = 'PURCHASE'
             AND COALESCE(t.pm_investment_type, '') = 'SIP'
            THEN 'SIP'

        WHEN t.pm_transaction_type = 'NORMAL_REDEEM'
            THEN 'REDEMPTION'

        WHEN t.pm_transaction_type IN ('MERGE_IN', 'MERGE_OUT')
             OR COALESCE(t.pm_investment_type, '') = 'MERGE'
            THEN 'MERGE'

        WHEN t.pm_transaction_type = 'DIVIDEND_REINVEST'
            THEN 'DIVIDEND_REINVEST'

        WHEN COALESCE(t.pm_investment_type, '') IN (
            'INTERNAL', 'EXTERNAL', 'COB_EXTR',
            'STPI_EXTR', 'STPO_EXTR', 'SWP_EXTR'
        )
            THEN COALESCE(t.pm_investment_type, 'UNKNOWN')

        WHEN t.pm_transaction_type IN ('SWITCH_IN', 'SWITCH_OUT')
             AND COALESCE(t.pm_investment_type, '') = ''
            THEN 'SWITCH_OTHER'

        ELSE 'OTHER'
    END AS investment_type_dashboard,

    -- -------------------------------------------------------------------------
    -- 2) sip_frequency_dashboard  (PDF: SIP Frequency — NULL shown explicitly)
    -- -------------------------------------------------------------------------
    CASE
        WHEN COALESCE(t.pm_investment_type, '') = 'SIP'
             OR (t.pm_transaction_type = 'PURCHASE' AND t.sip_frequency IS NOT NULL)
            THEN COALESCE(NULLIF(TRIM(t.sip_frequency), ''), 'NULL')
        ELSE 'NA'
    END AS sip_frequency_dashboard,

    -- -------------------------------------------------------------------------
    -- 3) reasons_dashboard  (PDF: Reasons — same as mf_silver_users_txns)
    -- -------------------------------------------------------------------------
    CASE
        WHEN t.remarks LIKE 'REV_PML_Existing Folio with SIP%'
            THEN 'REV_PML_Existing Folio with SIP'
        WHEN t.remarks LIKE 'REV_PML_%'
            THEN 'REV_PML_'
        WHEN t.remarks LIKE 'REV_BOB_%'
            THEN 'REV_BOB_'
        WHEN t.remarks LIKE 'ORD_PML_Balance Insufficient%'
            THEN 'ORD_PML_Balance Insufficient'
        WHEN t.remarks IS NULL OR TRIM(t.remarks) = ''
            THEN 'NA'
        ELSE 'Others'
    END AS reasons_dashboard,

    -- -------------------------------------------------------------------------
    -- 4) platform_dashboard  (PDF: Platform)
    -- -------------------------------------------------------------------------
    COALESCE(
        NULLIF(LOWER(JSON_EXTRACT_PATH_TEXT(t.x_created_user_agent, 'platform')), ''),
        'unknown'
    ) AS platform_dashboard,

    -- -------------------------------------------------------------------------
    -- 5) Boolean flags (for filters / pivots)
    -- -------------------------------------------------------------------------
    (t.pm_transaction_type = 'PURCHASE'
     AND COALESCE(t.pm_investment_type, '') = 'LUMPSUM')::BOOLEAN AS is_purchase_lumpsum,

    (t.pm_transaction_type = 'PURCHASE'
     AND COALESCE(t.pm_investment_type, '') = 'SIP')::BOOLEAN AS is_purchase_sip,

    (t.pm_transaction_type = 'NORMAL_REDEEM')::BOOLEAN AS is_redemption,

    (t.pm_transaction_type IN ('SWITCH_IN', 'SWITCH_OUT'))::BOOLEAN AS is_switch,

    (t.pm_transaction_type IN ('MERGE_IN', 'MERGE_OUT'))::BOOLEAN AS is_merge,

    (t.pm_transaction_type = 'DIVIDEND_REINVEST')::BOOLEAN AS is_dividend_reinvest,

    (t.pm_payment_status = 'PAYMENTDONE')::BOOLEAN AS is_payment_done,

    (t.pm_payment_status = 'PAYMENTFAILED')::BOOLEAN AS is_payment_failed,

    (t.pm_transaction_status IN (
        'SUCCESS', 'UPLOADED', 'AMOUNTCREDITED', 'TOBEUPLOADED'
    ))::BOOLEAN AS is_txn_success_leg,

    (t.pm_payment_status = 'PAYMENTDONE'
     AND t.pm_transaction_status IN (
         'SUCCESS', 'UPLOADED', 'AMOUNTCREDITED'
     ))::BOOLEAN AS is_fully_successful_purchase,

    -- -------------------------------------------------------------------------
    -- 6) dashboard_club_key — same grain as mf_silver_users_txns (for rollups)
    -- -------------------------------------------------------------------------
    COALESCE(DATE(t.transaction_date)::VARCHAR, '') || '|' ||
    COALESCE(t.sip_frequency, '') || '|' ||
    COALESCE(t.pm_transaction_type, '') || '|' ||
    COALESCE(t.pm_investment_type, '') || '|' ||
    COALESCE(t.pm_payment_status, '') || '|' ||
    COALESCE(t.pm_transaction_status, '') || '|' ||
    COALESCE(LOWER(JSON_EXTRACT_PATH_TEXT(t.x_created_user_agent, 'platform')), '') || '|' ||
    COALESCE(
        CASE
            WHEN t.remarks LIKE 'REV_PML_Existing Folio with SIP%' THEN 'REV_PML_Existing Folio with SIP'
            WHEN t.remarks LIKE 'REV_PML_%' THEN 'REV_PML_'
            WHEN t.remarks LIKE 'REV_BOB_%' THEN 'REV_BOB_'
            WHEN t.remarks LIKE 'ORD_PML_Balance Insufficient%' THEN 'ORD_PML_Balance Insufficient'
            WHEN t.remarks IS NULL OR TRIM(t.remarks) = '' THEN 'NA'
            ELSE 'Others'
        END,
        ''
    ) AS dashboard_club_key

FROM mf_transaction.mf_transaction t
WHERE DATE(t.transaction_date) >= DATE '2025-01-01')
