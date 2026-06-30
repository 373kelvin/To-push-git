-- Redash query export
-- id: 22588
-- name: New Query
-- created_at: 2026-05-20T05:06:49.723Z
-- updated_at: 2026-05-20T05:06:49.723Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- =============================================================================
-- SILVER: mf_txn_enriched  |  Redash → Amazon Redshift
-- Grain: 1 row per MF transaction (deduped on pm_transaction_id)
-- Source: mf_transaction.mf_transaction (bronze) — ONLY columns that exist in source
-- =============================================================================

-- CREATE SCHEMA IF NOT EXISTS silver;
-- DROP VIEW IF EXISTS silver.mf_txn_enriched;
-- CREATE VIEW silver.mf_txn_enriched AS

WITH src AS (
    SELECT
        id,
        pm_transaction_id,
        pm_user_id,
        pm_transaction_status,
        pm_payment_status,
        pm_transaction_type,
        pm_payment_method,
        pm_investment_type,
        investor_first_name,
        transaction_date,
        trade_date,
        purchase_date,
        nav_date,
        uploaded_at,
        created_at,
        reverse_feed_date,
        updated_at,
        pm_payment_date,
        amount,
        units,
        nav,
        isin,
        scheme_code,
        scheme_name,
        amc_code,
        pm_amc_code,
        pm_rta_code,
        folio_number,
        sip_frequency,
        sip_registration_number,
        installment_number,
        no_of_installments,
        mf_sip_entity,
        initiated_by_sip,
        bse_sip_date,
        bse_scheme_code,
        start_date,
        end_date,
        pm_mandate_id,
        third_party_payment,
        bd_txn_reference_no,
        utr_no,
        internal_ref_number,
        order_number,
        application_number,
        pan_no_enc,
        pan_valid,
        email_id,
        mobile_no,
        ucc,
        platform_type,
        user_type,
        sub_trxn_type,
        trxn_mode,
        refund_initiated_date,
        refund_processed_date,
        refund_requested_date,
        refund_utr_number,
        amount_credited_date,
        debit_date,
        investment_pack_id,
        mf_multi_order,
        mf_transaction_scheme,
        mf_transaction_meta,
        user_trxn_no,
        remarks,
        ROW_NUMBER() OVER (
            PARTITION BY pm_transaction_id
            ORDER BY COALESCE(transaction_date, created_at) DESC, created_at DESC
        ) AS rn
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_id IS NOT NULL
),

deduped AS (
    SELECT * FROM src WHERE rn = 1
)

SELECT
    id,
    pm_transaction_id,
    pm_user_id AS user_key,

    -- dates
    transaction_date::DATE AS transaction_date,
    DATE_TRUNC('month', transaction_date)::DATE AS txn_month,
    trade_date::DATE AS trade_date,
    purchase_date::DATE AS purchase_date,
    nav_date::DATE AS nav_date,
    created_at,
    uploaded_at,
    reverse_feed_date,
    updated_at,
    pm_payment_date,
    bse_sip_date::DATE AS bse_sip_date,
    start_date::DATE AS start_date,
    end_date::DATE AS end_date,
    debit_date::DATE AS debit_date,
    amount_credited_date::DATE AS amount_credited_date,
    refund_initiated_date,
    refund_processed_date,
    refund_requested_date,

    -- money / units
    amount::DECIMAL(18, 2) AS amount,
    units,
    nav,

    -- txn classification (raw)
    UPPER(TRIM(pm_investment_type)) AS pm_investment_type,
    UPPER(TRIM(pm_transaction_type)) AS pm_transaction_type,
    UPPER(TRIM(pm_payment_method)) AS pm_payment_method,
    UPPER(TRIM(pm_payment_status)) AS pm_payment_status,
    UPPER(TRIM(pm_transaction_status)) AS pm_transaction_status,
    UPPER(TRIM(sub_trxn_type)) AS sub_trxn_type,
    UPPER(TRIM(trxn_mode)) AS trxn_mode,

    -- derived status flags (validate enums with ops team)
    CASE
        WHEN UPPER(pm_transaction_status) IN ('SUCCESS', 'UPLOADED') THEN TRUE
        ELSE FALSE
    END AS is_txn_success,

    CASE
        WHEN UPPER(pm_payment_status) IN ('SUCCESS', 'PAYMENTSUCCESS', 'REQUESTRECEIVED')
            AND UPPER(pm_transaction_status) IN ('SUCCESS', 'UPLOADED') THEN TRUE
        ELSE FALSE
    END AS is_payment_success,

    CASE
        WHEN UPPER(pm_payment_status) IN ('PAYMENTFAILED', 'FAILED', 'REFUNDPROCESSED')
            OR UPPER(pm_transaction_status) IN ('FAILED', 'REJECTED') THEN TRUE
        ELSE FALSE
    END AS is_payment_failed,

    CASE
        WHEN refund_requested_date IS NOT NULL
            OR refund_processed_date IS NOT NULL THEN TRUE
        ELSE FALSE
    END AS is_refund_related,

    -- SIP detection (initiated_by_sip is VARCHAR in Redshift — not boolean)
    CASE
        WHEN LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR, ''))) IN ('true', 't', '1', 'yes', 'y')
            OR sip_registration_number IS NOT NULL
            OR sip_frequency IS NOT NULL
            OR mf_sip_entity IS NOT NULL
            OR bse_sip_date IS NOT NULL
            OR UPPER(COALESCE(pm_investment_type, '')) LIKE '%SIP%' THEN TRUE
        ELSE FALSE
    END AS is_sip,

    CASE
        WHEN LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR, ''))) IN ('true', 't', '1', 'yes', 'y')
            OR sip_registration_number IS NOT NULL
            OR UPPER(COALESCE(pm_investment_type, '')) LIKE '%SIP%' THEN 'SIP'
        WHEN UPPER(COALESCE(pm_transaction_type, '')) IN ('REDEMPTION', 'SELL') THEN 'REDEMPTION'
        WHEN UPPER(COALESCE(pm_transaction_type, '')) = 'PURCHASE' THEN 'LUMPSUM'
        ELSE 'OTHER'
    END AS txn_product_group,

    -- SIP attributes
    sip_frequency,
    sip_registration_number,
    installment_number,
    no_of_installments,
    mf_sip_entity,
    initiated_by_sip,
    bse_scheme_code,

    -- scheme / folio
    isin,
    scheme_code,
    scheme_name,
    amc_code,
    pm_amc_code,
    pm_rta_code,
    folio_number,
    mf_transaction_scheme,

    -- payment rails
    pm_mandate_id,
    pm_payment_method,
    bd_txn_reference_no,
    utr_no,
    refund_utr_number,
    third_party_payment,

    -- investor / platform
    investor_first_name,
    pan_no_enc,
    pan_valid,
    email_id,
    mobile_no,
    ucc,
    platform_type,
    user_type,
    user_trxn_no,
    order_number,
    internal_ref_number,
    application_number,
    investment_pack_id,
    mf_multi_order,
    mf_transaction_meta,
    remarks,

    CURRENT_TIMESTAMP AS _silver_loaded_at

FROM deduped
WHERE pm_user_id IS NOT NULL
limit 1000
