-- Redash query export
-- id: 22595
-- name: MF SILVER 2 trial
-- created_at: 2026-05-20T05:38:09.534Z
-- updated_at: 2026-05-20T05:38:21.600Z
-- tags: (none)
-- categories: mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- =============================================================================
-- QUERY   : Silver 2 — SIP events  |  Redash → Amazon Redshift
-- Grain   : 1 row per SIP installment transaction
-- Pattern : STANDALONE — Silver 1 enrichment is inlined as CTEs.
--           No analytics_team table needs to exist. Reads only from
--           mf_transaction.mf_transaction (bronze).
-- -----------------------------------------------------------------------------
-- DEPENDENCY MAP
--   External table : mf_transaction.mf_transaction  ← ONLY dependency
--   Inline CTEs    : src → deduped → mf_txn_enriched  (Silver 1 logic)
--   analytics_team : NOT referenced — no table creation required
-- -----------------------------------------------------------------------------
-- Validated   : 2026-05-20 via AGENT QUERY 22589 & 22591
--   · 129M SIP rows, initiated_by_sip = '1'/'0' (VARCHAR confirmed)
--   · installment_number + no_of_installments: 87% populated
--   · mf_sip_entity: 100% populated
--   · bse_sip_date: 62% | sip_registration_number: 58% | start_date: 28%
-- =============================================================================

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
),

-- ── Silver 1 enrichment (inlined) ─────────────────────────────────────────
mf_txn_enriched AS (
    SELECT
        pm_transaction_id,
        pm_user_id                                       AS user_key,
        transaction_date::DATE                           AS transaction_date,
        DATE_TRUNC('month', transaction_date)::DATE      AS txn_month,
        bse_sip_date::DATE                               AS bse_sip_date,
        start_date::DATE                                 AS start_date,
        end_date::DATE                                   AS end_date,
        debit_date::DATE                                 AS debit_date,
        created_at,
        amount::DECIMAL(18, 2)                           AS amount,
        units,
        nav,
        UPPER(TRIM(pm_payment_status))                   AS pm_payment_status,
        UPPER(TRIM(pm_transaction_status))               AS pm_transaction_status,
        UPPER(TRIM(pm_payment_method))                   AS pm_payment_method,
        UPPER(TRIM(pm_investment_type))                  AS pm_investment_type,
        UPPER(TRIM(pm_transaction_type))                 AS pm_transaction_type,

        -- payment flags
        CASE
            WHEN UPPER(pm_payment_status) IN ('SUCCESS','PAYMENTSUCCESS','REQUESTRECEIVED')
             AND UPPER(pm_transaction_status) IN ('SUCCESS','UPLOADED') THEN TRUE
            ELSE FALSE
        END AS is_payment_success,

        CASE
            WHEN UPPER(pm_payment_status) IN ('PAYMENTFAILED','FAILED','REFUNDPROCESSED')
              OR UPPER(pm_transaction_status) IN ('FAILED','REJECTED') THEN TRUE
            ELSE FALSE
        END AS is_payment_failed,

        -- SIP detection (initiated_by_sip is VARCHAR '1'/'0')
        CASE
            WHEN LOWER(TRIM(COALESCE(initiated_by_sip::VARCHAR,''))) IN ('true','t','1','yes','y')
              OR sip_registration_number IS NOT NULL
              OR sip_frequency IS NOT NULL
              OR mf_sip_entity IS NOT NULL
              OR bse_sip_date IS NOT NULL
              OR UPPER(COALESCE(pm_investment_type,'')) LIKE '%SIP%' THEN TRUE
            ELSE FALSE
        END AS is_sip,

        -- SIP attributes
        sip_frequency,
        sip_registration_number,
        installment_number,
        no_of_installments,
        mf_sip_entity,
        pm_mandate_id,

        -- scheme / folio
        isin,
        scheme_code,
        scheme_name,
        folio_number,
        pm_amc_code,

        -- platform
        platform_type,
        user_type,
        ucc,

        CURRENT_TIMESTAMP AS _silver_loaded_at
    FROM deduped
    WHERE pm_user_id IS NOT NULL
)

-- ── Silver 2: SIP-specific view ────────────────────────────────────────────
SELECT
    -- identity
    pm_transaction_id,
    user_key,

    -- time
    transaction_date,
    txn_month,
    bse_sip_date,
    start_date,
    end_date,
    debit_date,

    -- SIP registration
    sip_registration_number,
    mf_sip_entity,
    sip_frequency,
    pm_mandate_id,

    -- installment position
    installment_number,
    no_of_installments,

    CASE
        WHEN installment_number IS NOT NULL
         AND no_of_installments IS NOT NULL
         AND no_of_installments > 0
        THEN ROUND(100.0 * installment_number / no_of_installments, 2)
        ELSE NULL
    END AS sip_completion_pct,

    CASE
        WHEN installment_number IS NOT NULL
         AND no_of_installments IS NOT NULL
         AND installment_number = no_of_installments THEN TRUE
        ELSE FALSE
    END AS is_last_installment,

    -- SIP timeline lags
    CASE
        WHEN start_date IS NOT NULL AND transaction_date IS NOT NULL
        THEN DATEDIFF(day, start_date, transaction_date)
        ELSE NULL
    END AS days_since_sip_start,

    CASE
        WHEN bse_sip_date IS NOT NULL AND transaction_date IS NOT NULL
        THEN DATEDIFF(day, transaction_date, bse_sip_date)
        ELSE NULL
    END AS days_to_bse_debit,

    -- amount
    amount,
    units,
    nav,

    -- payment outcome
    pm_payment_status,
    pm_transaction_status,
    is_payment_success,
    is_payment_failed,

    CASE
        WHEN is_payment_success THEN 'SUCCESS'
        WHEN is_payment_failed  THEN 'FAILED'
        WHEN pm_transaction_status IN ('UPLOADED','PROCESSING') THEN 'PENDING'
        ELSE 'UNKNOWN'
    END AS sip_payment_outcome,

    -- scheme / folio
    isin,
    scheme_code,
    scheme_name,
    folio_number,
    pm_amc_code,

    -- platform
    platform_type,
    user_type,
    ucc,

    _silver_loaded_at,
    CURRENT_TIMESTAMP AS _sip_silver_loaded_at

FROM mf_txn_enriched
WHERE is_sip IS TRUE
limit 1000
