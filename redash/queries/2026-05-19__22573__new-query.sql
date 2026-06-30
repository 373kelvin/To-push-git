-- Redash query export
-- id: 22573
-- name: New Query
-- created_at: 2026-05-19T12:25:37.256Z
-- updated_at: 2026-05-19T12:25:37.256Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH

-- ── All MF transactions today (single scan) ───────────────────────────────────
mf_txn_today AS (
    SELECT
        pm_user_id::VARCHAR                  AS user_id,
        DATE_TRUNC('hour', transaction_date) AS hour_bucket,
        pm_transaction_id                    AS txn_id,
        pm_investment_type                   AS txn_category   -- 'SIP' | 'LUMPSUM'
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type    = 'PURCHASE'
      AND pm_payment_status      = 'PAYMENTDONE'
      AND pm_investment_type    IN ('SIP', 'LUMPSUM')
      AND transaction_date      IS NOT NULL
      AND transaction_date::date = CURRENT_DATE
),

-- ── New SIP registrations today ───────────────────────────────────────────────
new_sips_today AS (
    SELECT
        user_id::VARCHAR               AS user_id,
        DATE_TRUNC('hour', created_at) AS hour_bucket,
        id                             AS sip_id
    FROM mf_transaction.mf_user_sip
    WHERE DATE(created_at) = CURRENT_DATE
),

-- ── Cancelled SIPs today ──────────────────────────────────────────────────────
cancelled_sips_today AS (
    SELECT
        a.user_id::VARCHAR                     AS user_id,
        DATE_TRUNC('hour', d.created_date)     AS hour_bucket,
        a.id                                   AS sip_id
    FROM mf_transaction.mf_user_sip      a
    JOIN mf_transaction.deleted_user_sip d
        ON a.id = d.internal_ref_num
    WHERE a.status             = 'DELETED'
      AND DATE(d.created_date) = CURRENT_DATE
),

-- ── MF ES + ETF SIP orders today — equity order system (single scan) ──────────
eq_sip_orders_today AS (
    SELECT
        CAST(client_id AS VARCHAR)           AS user_id,
        DATE_TRUNC('hour', order_date_time)  AS hour_bucket,
        exch_order_no::VARCHAR               AS order_id,
        exch_instrument_type                           -- 'ES' = MF SIP | 'ETF' = ETF SIP
    FROM eq_summary.order_summary
    WHERE platform_name           = 'system-sip'
      AND traded_qty              > 0
      AND exch_instrument_type   IN ('ES', 'ETF')
      AND DATE(good_till_days_date) = CURRENT_DATE
),

-- ── Spine: every unique (hour, user) across all sources ───────────────────────
-- This ensures a user appears even if they only cancelled a SIP (no transaction)
all_events AS (
    SELECT hour_bucket, user_id FROM mf_txn_today
    UNION
    SELECT hour_bucket, user_id FROM new_sips_today
    UNION
    SELECT hour_bucket, user_id FROM cancelled_sips_today
    UNION
    SELECT hour_bucket, user_id FROM eq_sip_orders_today
)

-- ── Final: 1 row per (hour × user) ────────────────────────────────────────────
SELECT
    ae.hour_bucket                                                                    AS hour,
    ae.user_id,

    COUNT(DISTINCT t.txn_id)                                                          AS total_mf_transactions,
    COUNT(DISTINCT CASE WHEN t.txn_category = 'SIP'     THEN t.txn_id END)           AS mf_sip_transactions,
    COUNT(DISTINCT CASE WHEN t.txn_category = 'LUMPSUM' THEN t.txn_id END)           AS mf_lumpsum_transactions,
    COUNT(DISTINCT ns.sip_id)                                                         AS new_sips_registered,
    COUNT(DISTINCT cs.sip_id)                                                         AS cancelled_sips,
    COUNT(DISTINCT CASE WHEN eq.exch_instrument_type = 'ES'  THEN eq.order_id END)   AS mf_eq_sip_orders,
    COUNT(DISTINCT CASE WHEN eq.exch_instrument_type = 'ETF' THEN eq.order_id END)   AS etf_sip_orders

FROM            all_events          ae
LEFT JOIN mf_txn_today        t  ON ae.hour_bucket = t.hour_bucket  AND ae.user_id = t.user_id
LEFT JOIN new_sips_today      ns ON ae.hour_bucket = ns.hour_bucket AND ae.user_id = ns.user_id
LEFT JOIN cancelled_sips_today cs ON ae.hour_bucket = cs.hour_bucket AND ae.user_id = cs.user_id
LEFT JOIN eq_sip_orders_today eq  ON ae.hour_bucket = eq.hour_bucket AND ae.user_id = eq.user_id

GROUP BY 1, 2
ORDER BY 1, 2;
