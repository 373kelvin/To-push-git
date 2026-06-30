-- Redash query export
-- id: 22633
-- name: VW analytics_silver.mf_user_active_sip
-- created_at: 2026-05-20T17:50:21.918Z
-- updated_at: 2026-05-21T04:04:35.025Z
-- tags: (none)
-- categories: mf, eq_trading, payments
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- =============================================================================
-- QUERY   : vikas SILVER 2 — User-wise Active SIP Details
-- Folder  : vikas SILVER
-- Grain   : 1 row per user per active SIP
--           (one user with 3 active SIPs = 3 rows)
-- Source  : mf_transaction.mf_user_sip  (only dependency)
-- Schema  : analytics_team (standalone — no external views referenced)
-- =============================================================================
-- PURPOSE
--   Provides a clean, analyst-ready snapshot of every currently active SIP.
--   Answers questions like:
--     - Which users have active SIPs and in which schemes?
--     - When is the next payment due for each SIP?
--     - How many instalments are done vs remaining?
--     - What is the total MF commitment of active SIP users?
--     - Who has paused SIPs, and for how long?
--
--   Modelled similar to how client_master provides user-level equity data
--   (one row per user-account relationship), but here: one row per user-SIP.
--
-- STATUS FILTER
--   Includes status = 'ACTIVE' and 'PAUSED'
--   PAUSED SIPs are still registered / committed — analyst needs to see them.
--   DELETED SIPs are excluded.
-- =============================================================================
create view analytics_silver.mf_user_active_sip as 
SELECT
    -- ── SECTION 1: User Identification ────────────────────────────────────────
    user_id,
    ucc_id                                              AS ucc,

    -- ── SECTION 2: SIP Identity ───────────────────────────────────────────────
    id                                                  AS sip_id,
    sip_registration_number,

    -- ── SECTION 3: Scheme / Fund ──────────────────────────────────────────────
    scheme_name,
    scheme_code,
    bse_scheme_code,
    isin,
    amc_code,
    folio_number,

    -- ── SECTION 4: SIP Amount & Frequency ────────────────────────────────────
    ROUND(amount::DECIMAL(18,2), 2)                     AS sip_amount,
    sip_frequency,              -- DAILY / WEEKLY / MONTHLY
    special_type,               -- WEEKLY sub-type if applicable

    -- Day trigger:
    -- For MONTHLY  → sip_day = day of month (e.g. 5 = 5th every month)
    -- For WEEKLY   → sip_day = day of week (1=Mon … 7=Sun depending on BSE spec)
    -- For DAILY    → sip_day = NULL (runs every trading day)
    sip_day,

    -- ── SECTION 5: Key Dates ──────────────────────────────────────────────────
    next_sip_date::DATE                                 AS next_sip_date,
    sip_start_date::DATE                                AS sip_start_date,
    sip_end_date::DATE                                  AS sip_end_date,
    sip_registered_date::DATE                           AS sip_registered_date,

    -- How long has this SIP been running?
    DATEDIFF('day', sip_start_date::DATE, CURRENT_DATE) AS days_running,
    DATEDIFF('month', sip_start_date::DATE, CURRENT_DATE) AS months_running,

    -- ── SECTION 6: Instalment Progress ───────────────────────────────────────
    installment_done,
    installment_pending,
    total_installments,

    -- Completion percentage (NULL if total_installments = 0 or unknown)
    CASE
        WHEN total_installments > 0
        THEN ROUND(100.0 * installment_done / total_installments, 1)
        ELSE NULL
    END                                                 AS completion_pct,

    -- Derived rupee amounts
    ROUND((installment_done    * amount)::DECIMAL(18,2), 2) AS amount_invested_so_far,
    ROUND((installment_pending * amount)::DECIMAL(18,2), 2) AS amount_remaining,
    ROUND((total_installments  * amount)::DECIMAL(18,2), 2) AS total_sip_commitment,

    -- ── SECTION 7: Status & Pause Details ────────────────────────────────────
    status                                              AS sip_status,   -- ACTIVE / PAUSED

    CASE WHEN sip_paused_date IS NOT NULL THEN TRUE ELSE FALSE END
                                                        AS is_paused,

    sip_paused_date::DATE                               AS sip_paused_date,
    sip_resume_date::DATE                               AS sip_resume_date,
    pause_duration,             -- in months (set by user when pausing)
    paused_months,              -- how many months already paused

    -- Days since paused (if currently paused)
    CASE
        WHEN sip_paused_date IS NOT NULL AND sip_resume_date IS NULL
        THEN DATEDIFF('day', sip_paused_date::DATE, CURRENT_DATE)
        ELSE NULL
    END                                                 AS days_currently_paused,

    -- ── SECTION 8: Payment & Mandate ─────────────────────────────────────────
    pm_payment_method,
    default_payment_method,
    mandate_status,
    bse_mandate_id,
    pm_mandate_id,

    -- ── SECTION 9: Platform & Meta ────────────────────────────────────────────
    platform_type,              -- APP / WEB
    investment_pack_id,         -- investment pack / bundle reference
    is_pay_later,
    payment_sip_type,

    -- Parent / child SIP linkage (for step-up or multi-SIP packs)
    parent_sip,
    child_sip,
    mf_multi_order,

    -- ── SECTION 10: SIP Creation Audit ───────────────────────────────────────
    created_at::DATE                                    AS sip_created_date,
    updated_at::DATE                                    AS sip_last_updated_date,

    -- ── Audit ─────────────────────────────────────────────────────────────────
    CURRENT_TIMESTAMP                                   AS _query_run_at

FROM mf_transaction.mf_user_sip
WHERE status IN ('ACTIVE', 'PAUSED')
AND user_id IS NOT NULL
ORDER BY user_id, sip_start_date DESC
--limit 100000
