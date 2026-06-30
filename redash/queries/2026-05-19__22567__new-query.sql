-- Redash query export
-- id: 22567
-- name: New Query
-- created_at: 2026-05-19T11:29:10.524Z
-- updated_at: 2026-05-19T11:29:10.524Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- ============================================================
-- CURRENT DAY MF TRANSACTION SNAPSHOT
-- ============================================================

WITH

-- ── Single scan: MF transactions today ──────────────────────
mf_txn_today AS (
    SELECT
        pm_user_id::VARCHAR         AS user_id,
        pm_transaction_id           AS txn_id,
        pm_investment_type          AS txn_category   -- 'SIP' or 'LUMPSUM'
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type        = 'PURCHASE'
      AND pm_payment_status          = 'PAYMENTDONE'
      AND pm_investment_type        IN ('SIP', 'LUMPSUM')
      AND transaction_date          IS NOT NULL
      AND transaction_date::date     = CURRENT_DATE
),

-- ── Single scan: New SIP registrations today ─────────────────
new_sips_today AS (
    SELECT
        user_id::VARCHAR            AS user_id,
        id                          AS sip_id
    FROM mf_transaction.mf_user_sip
    WHERE DATE(created_at) = CURRENT_DATE
),

-- ── Single scan: Cancelled SIPs today ────────────────────────
cancelled_sips_today AS (
    SELECT
        a.user_id::VARCHAR          AS user_id,
        a.id                        AS sip_id
    FROM mf_transaction.mf_user_sip a
    JOIN mf_transaction.deleted_user_sip d
        ON a.id = d.internal_ref_num
    WHERE a.status            = 'DELETED'
      AND DATE(d.created_date) = CURRENT_DATE
),

-- ── Single scan: MF (ES) SIP orders today — equity order system ──
mf_sip_orders_today AS (
    SELECT CAST(client_id AS VARCHAR) AS user_id
    FROM eq_summary.order_summary
    WHERE exch_instrument_type    = 'ES'
      AND platform_name           = 'system-sip'
      AND traded_qty              > 0
      AND DATE(good_till_days_date) = CURRENT_DATE
    GROUP BY 1
),

-- ── Single scan: ETF SIP orders today ────────────────────────
etf_sip_orders_today AS (
    SELECT CAST(client_id AS VARCHAR) AS user_id
    FROM eq_summary.order_summary
    WHERE exch_instrument_type    = 'ETF'
      AND platform_name           = 'system-sip'
      AND traded_qty              > 0
      AND DATE(good_till_days_date) = CURRENT_DATE
    GROUP BY 1
)

SELECT
    CURRENT_DATE                                                             AS today,

    -- ── MF Transactions (All) ──────────────────────────────────────────
    COUNT(DISTINCT t.txn_id)                                                 AS total_mf_transactions,
    COUNT(DISTINCT t.user_id)                                                AS total_mf_txn_users,

    -- ── MF SIP Instalments ────────────────────────────────────────────
    COUNT(DISTINCT CASE WHEN t.txn_category = 'SIP'     THEN t.txn_id  END) AS mf_sip_transactions,
    COUNT(DISTINCT CASE WHEN t.txn_category = 'SIP'     THEN t.user_id END) AS mf_sip_txn_users,

    -- ── MF Lumpsum ────────────────────────────────────────────────────
    COUNT(DISTINCT CASE WHEN t.txn_category = 'LUMPSUM' THEN t.txn_id  END) AS mf_lumpsum_transactions,
    COUNT(DISTINCT CASE WHEN t.txn_category = 'LUMPSUM' THEN t.user_id END) AS mf_lumpsum_txn_users,

    -- ── New SIPs Registered Today ─────────────────────────────────────
    COUNT(DISTINCT ns.sip_id)                                                AS new_sips_registered,
    COUNT(DISTINCT ns.user_id)                                               AS new_sip_users,

    -- ── Cancelled SIPs Today ──────────────────────────────────────────
    COUNT(DISTINCT cs.sip_id)                                                AS cancelled_sips_today,
    COUNT(DISTINCT cs.user_id)                                               AS cancelled_sip_users_today,

    -- ── MF SIP Orders (equity order system — ES type) ─────────────────
    COUNT(DISTINCT ms.user_id)                                               AS mf_eq_sip_users_today,

    -- ── ETF SIP Orders ────────────────────────────────────────────────
    COUNT(DISTINCT es.user_id)                                               AS etf_sip_users_today

FROM            mf_txn_today          t
FULL OUTER JOIN new_sips_today        ns ON t.user_id = ns.user_id
FULL OUTER JOIN cancelled_sips_today  cs ON COALESCE(t.user_id, ns.user_id) = cs.user_id
FULL OUTER JOIN mf_sip_orders_today   ms ON COALESCE(t.user_id, ns.user_id, cs.user_id) = ms.user_id
FULL OUTER JOIN etf_sip_orders_today  es ON COALESCE(t.user_id, ns.user_id, cs.user_id, ms.user_id) = es.user_id
;
