-- Redash query export
-- id: 22576
-- name: sip MF/eq hourly datta
-- created_at: 2026-05-19T12:36:30.649Z
-- updated_at: 2026-05-21T03:23:29.695Z
-- tags: (none)
-- categories: mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH

-- ── Derive D0, D-1, D-7 trading dates from MF transaction history ─────────────
trade_dates AS (
    SELECT
        CURRENT_DATE                                                        AS d0,

        MAX(CASE
            WHEN transaction_date::date < CURRENT_DATE
            THEN transaction_date::date
        END)                                                                AS d_minus_1,

        MAX(CASE
            WHEN transaction_date::date < CURRENT_DATE - INTERVAL '6 day'
            THEN transaction_date::date
        END)                                                                AS d_minus_7

    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type  = 'PURCHASE'
      AND pm_payment_status    = 'PAYMENTDONE'
      AND pm_investment_type  IN ('SIP', 'LUMPSUM')
      AND transaction_date    IS NOT NULL
),

-- ── 1. MF Transactions — D0, D-1, D-7 ───────────────────────────────────────
mf_txn_base AS (
    SELECT
        pm_user_id::VARCHAR                  AS user_id,
        DATE_TRUNC('hour', transaction_date) AS hour_bucket,
        transaction_date::date               AS trade_date,
        pm_transaction_id                    AS txn_id,
        pm_investment_type                   AS txn_category   -- 'SIP' | 'LUMPSUM'
    FROM mf_transaction.mf_transaction
    CROSS JOIN trade_dates td
    WHERE pm_transaction_type    = 'PURCHASE'
      AND pm_payment_status      = 'PAYMENTDONE'
      AND pm_investment_type    IN ('SIP', 'LUMPSUM')
      AND transaction_date      IS NOT NULL
      AND transaction_date::date IN (td.d0, td.d_minus_1, td.d_minus_7)
),

-- ── 2. New SIP registrations — D0, D-1, D-7 ──────────────────────────────────
new_sips_base AS (
    SELECT
        user_id::VARCHAR               AS user_id,
        DATE_TRUNC('hour', created_at) AS hour_bucket,
        created_at::date               AS trade_date,
        id                             AS sip_id
    FROM mf_transaction.mf_user_sip
    CROSS JOIN trade_dates td
    WHERE created_at::date IN (td.d0, td.d_minus_1, td.d_minus_7)
),

-- ── 3. Deleted / Cancelled SIPs — D0, D-1, D-7 ───────────────────────────────
deleted_sips_base AS (
    SELECT
        a.user_id::VARCHAR                 AS user_id,
        DATE_TRUNC('hour', d.created_date) AS hour_bucket,
        d.created_date::date               AS trade_date,
        a.id                               AS sip_id
    FROM mf_transaction.mf_user_sip      a
    JOIN mf_transaction.deleted_user_sip d
        ON a.id = d.internal_ref_num
    CROSS JOIN trade_dates td
    WHERE a.status               = 'DELETED'
      AND d.created_date::date  IN (td.d0, td.d_minus_1, td.d_minus_7)
),

-- ── 4. MF ES + ETF SIP orders — D0, D-1, D-7 ────────────────────────────────
eq_sip_orders_base AS (
    SELECT
        CAST(client_id AS VARCHAR)           AS user_id,
        DATE_TRUNC('hour', order_date_time)  AS hour_bucket,
        order_date_time::date                AS trade_date,
        exch_order_no::VARCHAR               AS order_id,
        exch_instrument_type                           -- 'ES' = MF SIP | 'ETF' = ETF SIP
    FROM eq_summary.order_summary
    CROSS JOIN trade_dates td
    WHERE platform_name          = 'system-sip'
      AND traded_qty             > 0
      AND exch_instrument_type  IN ('ES', 'ETF')
      AND order_date_time::date IN (td.d0, td.d_minus_1, td.d_minus_7)
),

-- ── 5. Spine: every unique (trade_date, hour, user) across all sources ────────
all_events AS (
    SELECT trade_date, hour_bucket, user_id FROM mf_txn_base
    UNION
    SELECT trade_date, hour_bucket, user_id FROM new_sips_base
    UNION
    SELECT trade_date, hour_bucket, user_id FROM deleted_sips_base
    UNION
    SELECT trade_date, hour_bucket, user_id FROM eq_sip_orders_base
)

-- ── Final output: 1 row per (trade_date × hour × user) ───────────────────────
SELECT
    ae.trade_date,
    ae.hour_bucket                                                                  AS hour,
    ae.user_id,

    -- Total MF transactions
    COUNT(DISTINCT t.txn_id)                                                        AS total_mf_transactions,

    -- MF SIP instalments
    COUNT(DISTINCT CASE WHEN t.txn_category = 'SIP'     THEN t.txn_id END)         AS mf_sip_transactions,

    -- MF Lumpsum
    COUNT(DISTINCT CASE WHEN t.txn_category = 'LUMPSUM' THEN t.txn_id END)         AS mf_lumpsum_transactions,

    -- New SIPs registered
    COUNT(DISTINCT ns.sip_id)                                                       AS new_sips_registered,

    -- Deleted / Cancelled SIPs
    COUNT(DISTINCT ds.sip_id)                                                       AS deleted_sips,

    -- MF (ES) SIP orders via equity order system
    COUNT(DISTINCT CASE WHEN eq.exch_instrument_type = 'ES'  THEN eq.order_id END) AS mf_eq_sip_orders,

    -- ETF SIP orders via equity order system
    COUNT(DISTINCT CASE WHEN eq.exch_instrument_type = 'ETF' THEN eq.order_id END) AS etf_sip_orders

FROM             all_events           ae
LEFT JOIN mf_txn_base          t  ON ae.trade_date = t.trade_date AND ae.hour_bucket = t.hour_bucket AND ae.user_id = t.user_id
LEFT JOIN new_sips_base        ns ON ae.trade_date = ns.trade_date AND ae.hour_bucket = ns.hour_bucket AND ae.user_id = ns.user_id
LEFT JOIN deleted_sips_base    ds ON ae.trade_date = ds.trade_date AND ae.hour_bucket = ds.hour_bucket AND ae.user_id = ds.user_id
LEFT JOIN eq_sip_orders_base   eq ON ae.trade_date = eq.trade_date AND ae.hour_bucket = eq.hour_bucket AND ae.user_id = eq.user_id

GROUP BY 1, 2, 3
ORDER BY 1, 2, 3;
