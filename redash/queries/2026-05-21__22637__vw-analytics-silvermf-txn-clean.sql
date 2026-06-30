-- Redash query export
-- id: 22637
-- name: VW analytics_silver.mf_txn_clean
-- created_at: 2026-05-20T21:16:06.925Z
-- updated_at: 2026-05-21T04:26:50.359Z
-- tags: (none)
-- categories: mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- =============================================================================
-- QUERY   : vikas SILVER 1 — MF Transaction Clean Layer
-- Folder  : vikas SILVER
-- Grain   : 1 row per unique, deduplicated MF transaction
-- Source  : mf_transaction.mf_transaction  (only dependency)
-- Schema  : analytics_team (standalone — no external views referenced)
-- =============================================================================
-- PURPOSE
--   The raw mf_transaction table has:
--     1. Duplicate rows for the same pm_transaction_id (retry / resync rows)
--     2. Raw status codes (e.g. "PAYMENTSUCCESS") that require interpretation
--     3. No derived business flags (SIP vs Lumpsum, success vs failure)
--     4. Inconsistent naming (pm_user_id, pm_transaction_id, etc.)
--
--   This query provides ONE clean, readable, analyst-friendly row per transaction.
--   Designed to be the most readable entry point into MF transaction data.
-- =============================================================================
create view analytics_silver.mf_txn_clean as 
WITH src AS (
    SELECT
        -- ── identity ─────────────────────────────────────────────────────
        pm_transaction_id,
        pm_user_id,
        ucc,

        -- ── transaction dates ─────────────────────────────────────────────
        transaction_date::DATE          AS transaction_date,
        created_at::TIMESTAMP           AS created_at,
        updated_at::TIMESTAMP           AS updated_at,

        -- ── transaction type & investment mode ────────────────────────────
        pm_transaction_type,
        pm_investment_type,

        -- ── status fields (raw) ───────────────────────────────────────────
        pm_transaction_status,
        pm_payment_status,

        -- ── financial fields ──────────────────────────────────────────────
        amount,
        units,
        nav,

        -- ── scheme / fund fields ──────────────────────────────────────────
        isin,
        scheme_code,
        scheme_name,
        pm_amc_code,
        amc_code,
        folio_number,

        -- ── SIP linkage ───────────────────────────────────────────────────
        sip_registration_number,
        sip_frequency,
        mf_sip_entity,
        initiated_by_sip,
        bse_sip_date,

        -- ── payment fields ────────────────────────────────────────────────
        pm_payment_method,
        pm_payment_date,
        third_party_payment,
        refund_requested_date,
        refund_initiated_date,
        refund_processed_date,
        refund_utr_number,

        -- ── platform / channel ────────────────────────────────────────────
        platform_type,

        -- dedup rank: keep latest row per transaction ID
        ROW_NUMBER() OVER (
            PARTITION BY pm_transaction_id
            ORDER BY
                COALESCE(transaction_date, created_at) DESC,
                created_at DESC
        ) AS _rn

    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_id IS NOT NULL
),

deduped AS (
    SELECT * FROM src WHERE _rn = 1
)

-- ── Clean Output ──────────────────────────────────────────────────────────────
SELECT
    -- ── SECTION 1: User Identification ───────────────────────────────────────
    pm_user_id                                          AS user_id,
    ucc,                            -- exchange-assigned Unique Client Code

    -- ── SECTION 2: Transaction Identity ──────────────────────────────────────
    pm_transaction_id                                   AS txn_id,
    sip_registration_number,

    -- ── SECTION 3: Dates ─────────────────────────────────────────────────────
    transaction_date,
    DATE_TRUNC('month', transaction_date)::DATE         AS txn_month,
    DATE_TRUNC('week',  transaction_date)::DATE         AS txn_week,
    created_at,
    updated_at,
    DATEDIFF('day', created_at::DATE, CURRENT_DATE)     AS txn_age_days,

    -- ── SECTION 4: Product Classification (clean, readable) ──────────────────
    CASE
        WHEN LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR,''))) IN ('true','t','1','yes','y')
          OR sip_registration_number IS NOT NULL
          OR sip_frequency IS NOT NULL
          OR mf_sip_entity IS NOT NULL
          OR bse_sip_date IS NOT NULL
          OR UPPER(COALESCE(pm_investment_type,'')) LIKE '%SIP%'
        THEN TRUE ELSE FALSE
    END                                                 AS is_sip,

    CASE
        WHEN LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR,''))) IN ('true','t','1','yes','y')
          OR sip_registration_number IS NOT NULL
          OR UPPER(COALESCE(pm_investment_type,'')) LIKE '%SIP%'
        THEN 'SIP'
        WHEN UPPER(COALESCE(pm_transaction_type,'')) IN ('INSTANT_REDEEM','NORMAL_REDEEM')
        THEN 'Redemption'
        WHEN UPPER(COALESCE(pm_transaction_type,'')) = 'SWITCH'
        THEN 'Switch'
        WHEN UPPER(COALESCE(pm_transaction_type,'')) = 'PURCHASE'
        THEN 'Lumpsum'
        ELSE 'Other'
    END                                                 AS product_type,

    sip_frequency,                  -- DAILY / WEEKLY / MONTHLY

    -- ── SECTION 5: Status (human-readable) ───────────────────────────────────
    pm_transaction_status                               AS txn_status_raw,
    pm_payment_status                                   AS payment_status_raw,

    CASE UPPER(pm_transaction_status)
        WHEN 'SUCCESS'   THEN 'Success'
        WHEN 'UPLOADED'  THEN 'Uploaded'
        WHEN 'FAILED'    THEN 'Failed'
        WHEN 'REJECTED'  THEN 'Rejected'
        WHEN 'PENDING'   THEN 'Pending'
        WHEN 'INPROGRESS' THEN 'In Progress'
        ELSE COALESCE(pm_transaction_status, 'Unknown')
    END                                                 AS txn_status,

    CASE UPPER(pm_payment_status)
        WHEN 'SUCCESS'          THEN 'Success'
        WHEN 'PAYMENTSUCCESS'   THEN 'Success'
        WHEN 'REQUESTRECEIVED'  THEN 'Request Received'
        WHEN 'PAYMENTFAILED'    THEN 'Failed'
        WHEN 'FAILED'           THEN 'Failed'
        WHEN 'REFUNDPROCESSED'  THEN 'Refunded'
        WHEN 'PENDING'          THEN 'Pending'
        ELSE COALESCE(pm_payment_status, 'Unknown')
    END                                                 AS payment_status,

    -- simple boolean flags
    CASE
        WHEN UPPER(pm_transaction_status) IN ('SUCCESS','UPLOADED') THEN TRUE
        ELSE FALSE
    END                                                 AS is_txn_success,

    CASE
        WHEN UPPER(pm_payment_status)     IN ('SUCCESS','PAYMENTSUCCESS','REQUESTRECEIVED')
         AND UPPER(pm_transaction_status) IN ('SUCCESS','UPLOADED')
        THEN TRUE ELSE FALSE
    END                                                 AS is_fully_successful,

    CASE
        WHEN UPPER(pm_payment_status)     IN ('PAYMENTFAILED','FAILED','REFUNDPROCESSED')
          OR UPPER(pm_transaction_status) IN ('FAILED','REJECTED')
        THEN TRUE ELSE FALSE
    END                                                 AS is_failed,

    CASE
        WHEN refund_requested_date IS NOT NULL THEN TRUE ELSE FALSE
    END                                                 AS is_refund_requested,

    -- ── SECTION 6: Financials ─────────────────────────────────────────────────
    ROUND(amount::DECIMAL(18,2), 2)                     AS amount,
    units,
    ROUND(nav::DECIMAL(18,4), 4)                        AS nav,

    -- ── SECTION 7: Scheme / Fund ──────────────────────────────────────────────
    isin,
    scheme_code,
    scheme_name,
    pm_amc_code,
    amc_code,
    folio_number,

    -- ── SECTION 8: Payment & Refund ───────────────────────────────────────────
    pm_payment_method                                   AS payment_method,
    pm_payment_date                                     AS payment_date,
    third_party_payment,
    refund_requested_date,
    refund_initiated_date,
    refund_processed_date,
    refund_utr_number,
    CASE
        WHEN refund_requested_date IS NOT NULL AND refund_processed_date IS NOT NULL
        THEN DATEDIFF('day', refund_requested_date::DATE, refund_processed_date::DATE)
    END                                                 AS refund_processing_days,

    -- ── SECTION 9: Platform / Channel ────────────────────────────────────────
    platform_type,

    -- ── SECTION 10: SIP Meta ─────────────────────────────────────────────────
    mf_sip_entity,
    bse_sip_date,

    -- ── Audit ─────────────────────────────────────────────────────────────────
    CURRENT_TIMESTAMP                                   AS _query_run_at

FROM deduped
WHERE pm_user_id IS NOT NULL
ORDER BY transaction_date DESC, txn_id
--limit 1000
