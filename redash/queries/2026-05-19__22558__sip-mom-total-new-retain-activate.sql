-- Redash query export
-- id: 22558
-- name: SIP MOM total , new , retain , activate
-- created_at: 2026-05-19T08:21:20.211Z
-- updated_at: 2026-05-19T10:08:35.721Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with month_series AS (
    SELECT date_trunc('month', dateadd(month, n, '2025-01-01'::date)) AS ref_month
    FROM (
        SELECT 0 AS n  UNION ALL SELECT 1  UNION ALL SELECT 2
        UNION ALL SELECT 3  UNION ALL SELECT 4  UNION ALL SELECT 5
        UNION ALL SELECT 6  UNION ALL SELECT 7  UNION ALL SELECT 8
        UNION ALL SELECT 9  UNION ALL SELECT 10 UNION ALL SELECT 11
        UNION ALL SELECT 12 UNION ALL SELECT 13 UNION ALL SELECT 14
        UNION ALL SELECT 15 UNION ALL SELECT 16 UNION ALL SELECT 17
    ) nums
    WHERE dateadd(month, n, '2025-01-01'::date) <= CURRENT_DATE
),

first_mf_cte AS (
    SELECT cast(client_id as varchar) as user_id,
           min(date(good_till_days_date)) as first_sip_date
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ES'
      AND platform_name = 'system-sip'
      AND traded_qty > 0
    GROUP BY 1
),

etf_sip_first_cte AS (
    SELECT cast(client_id as varchar) as user_id,
           min(date(good_till_days_date)) as etf_sip_first_dt
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND platform_name = 'system-sip'
      AND traded_qty > 0
    GROUP BY 1
),

-- Single scan of MF table, tag each row to its month bucket
eq_sip_all AS (
    SELECT
        cast(client_id as varchar) AS user_id,
        date_trunc('month', date(good_till_days_date)) AS txn_month
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ES'
      AND platform_name = 'system-sip'
      AND traded_qty > 0
    GROUP BY 1, 2
),

-- Single scan of ETF table, tag each row to its month bucket
etf_sip_all AS (
    SELECT
        cast(client_id as varchar) AS user_id,
        date_trunc('month', date(good_till_days_date)) AS txn_month
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND platform_name = 'system-sip'
      AND traded_qty > 0
    GROUP BY 1, 2
),

-- For each (user, ref_month): derive flags in one pass using self-join on activity CTEs
eq_flags AS (
    SELECT
        m.ref_month,
        t.user_id,
        MAX(CASE WHEN t1.user_id IS NOT NULL THEN 1 ELSE 0 END) AS has_t_minus_1,
        MAX(CASE WHEN tb.user_id IS NOT NULL THEN 1 ELSE 0 END) AS has_before_t_minus_1
    FROM month_series m
    JOIN eq_sip_all t  ON t.txn_month = m.ref_month
    LEFT JOIN eq_sip_all t1 ON t.user_id = t1.user_id
        AND t1.txn_month = dateadd(month, -1, m.ref_month)
    LEFT JOIN eq_sip_all tb ON t.user_id = tb.user_id
        AND tb.txn_month < dateadd(month, -1, m.ref_month)
    GROUP BY 1, 2
),

etf_flags AS (
    SELECT
        m.ref_month,
        t.user_id,
        MAX(CASE WHEN t1.user_id IS NOT NULL THEN 1 ELSE 0 END) AS has_t_minus_1,
        MAX(CASE WHEN tb.user_id IS NOT NULL THEN 1 ELSE 0 END) AS has_before_t_minus_1
    FROM month_series m
    JOIN etf_sip_all t  ON t.txn_month = m.ref_month
    LEFT JOIN etf_sip_all t1 ON t.user_id = t1.user_id
        AND t1.txn_month = dateadd(month, -1, m.ref_month)
    LEFT JOIN etf_sip_all tb ON t.user_id = tb.user_id
        AND tb.txn_month < dateadd(month, -1, m.ref_month)
    GROUP BY 1, 2
),

all_sip_t_month AS (
    SELECT ref_month, user_id FROM eq_flags
    UNION
    SELECT ref_month, user_id FROM etf_flags
)

SELECT
    COALESCE(eq.ref_month, etf.ref_month)::date                                                                                   AS month,

    -- TOTAL
    COUNT(DISTINCT a.user_id)                                                                                                  AS total_sip_users,
    COUNT(DISTINCT eq.user_id)                                                                                                 AS total_eq_sip_users,
    COUNT(DISTINCT etf.user_id)                                                                                                AS total_etf_sip_users,

    -- EQ SIP
    COUNT(DISTINCT CASE WHEN date_trunc('month', f_eq.first_sip_date) = eq.ref_month THEN eq.user_id END)                     AS eq_new,
    COUNT(DISTINCT CASE WHEN eq.has_t_minus_1 = 1                                     THEN eq.user_id END)                    AS eq_retain,
    COUNT(DISTINCT CASE WHEN eq.has_before_t_minus_1 = 1 AND eq.has_t_minus_1 = 0    THEN eq.user_id END)                    AS eq_activation,

    -- ETF SIP
    COUNT(DISTINCT CASE WHEN date_trunc('month', f_etf.etf_sip_first_dt) = etf.ref_month THEN etf.user_id END)               AS etf_new,
    COUNT(DISTINCT CASE WHEN etf.has_t_minus_1 = 1                                        THEN etf.user_id END)               AS etf_retain,
    COUNT(DISTINCT CASE WHEN etf.has_before_t_minus_1 = 1 AND etf.has_t_minus_1 = 0      THEN etf.user_id END)               AS etf_activation

FROM eq_flags eq
FULL OUTER JOIN etf_flags etf
    ON eq.ref_month = etf.ref_month AND eq.user_id = etf.user_id
LEFT JOIN first_mf_cte f_eq        ON eq.user_id  = f_eq.user_id
LEFT JOIN etf_sip_first_cte f_etf  ON etf.user_id = f_etf.user_id
LEFT JOIN all_sip_t_month a
    ON a.ref_month = COALESCE(eq.ref_month, etf.ref_month)
    AND a.user_id  = COALESCE(eq.user_id,  etf.user_id)
GROUP BY 1
ORDER BY 1;
