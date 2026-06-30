-- Redash query export
-- id: 22565
-- name: SIP DOD
-- created_at: 2026-05-19T10:56:29.673Z
-- updated_at: 2026-05-19T10:57:32.487Z
-- tags: (none)
-- categories: mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH

day_series AS (
    SELECT '2026-02-01'::date + n AS ref_date
    FROM (
        SELECT 0 AS n  UNION ALL SELECT 1  UNION ALL SELECT 2  UNION ALL SELECT 3
        UNION ALL SELECT 4  UNION ALL SELECT 5  UNION ALL SELECT 6  UNION ALL SELECT 7
        UNION ALL SELECT 8  UNION ALL SELECT 9  UNION ALL SELECT 10 UNION ALL SELECT 11
        UNION ALL SELECT 12 UNION ALL SELECT 13 UNION ALL SELECT 14 UNION ALL SELECT 15
        UNION ALL SELECT 16 UNION ALL SELECT 17 UNION ALL SELECT 18 UNION ALL SELECT 19
        UNION ALL SELECT 20 UNION ALL SELECT 21 UNION ALL SELECT 22 UNION ALL SELECT 23
        UNION ALL SELECT 24 UNION ALL SELECT 25 UNION ALL SELECT 26 UNION ALL SELECT 27
        UNION ALL SELECT 28 UNION ALL SELECT 29 UNION ALL SELECT 30 UNION ALL SELECT 31
        UNION ALL SELECT 32 UNION ALL SELECT 33 UNION ALL SELECT 34 UNION ALL SELECT 35
        UNION ALL SELECT 36 UNION ALL SELECT 37 UNION ALL SELECT 38 UNION ALL SELECT 39
        UNION ALL SELECT 40 UNION ALL SELECT 41 UNION ALL SELECT 42 UNION ALL SELECT 43
        UNION ALL SELECT 44 UNION ALL SELECT 45 UNION ALL SELECT 46 UNION ALL SELECT 47
        UNION ALL SELECT 48 UNION ALL SELECT 49 UNION ALL SELECT 50 UNION ALL SELECT 51
        UNION ALL SELECT 52 UNION ALL SELECT 53 UNION ALL SELECT 54 UNION ALL SELECT 55
        UNION ALL SELECT 56 UNION ALL SELECT 57 UNION ALL SELECT 58 UNION ALL SELECT 59
        UNION ALL SELECT 60 UNION ALL SELECT 61 UNION ALL SELECT 62 UNION ALL SELECT 63
        UNION ALL SELECT 64 UNION ALL SELECT 65 UNION ALL SELECT 66 UNION ALL SELECT 67
        UNION ALL SELECT 68 UNION ALL SELECT 69 UNION ALL SELECT 70 UNION ALL SELECT 71
        UNION ALL SELECT 72 UNION ALL SELECT 73 UNION ALL SELECT 74 UNION ALL SELECT 75
        UNION ALL SELECT 76 UNION ALL SELECT 77 UNION ALL SELECT 78 UNION ALL SELECT 79
        UNION ALL SELECT 80 UNION ALL SELECT 81 UNION ALL SELECT 82 UNION ALL SELECT 83
        UNION ALL SELECT 84 UNION ALL SELECT 85 UNION ALL SELECT 86 UNION ALL SELECT 87
        UNION ALL SELECT 88 UNION ALL SELECT 89 UNION ALL SELECT 90 UNION ALL SELECT 91
        UNION ALL SELECT 92 UNION ALL SELECT 93 UNION ALL SELECT 94 UNION ALL SELECT 95
        UNION ALL SELECT 96 UNION ALL SELECT 97 UNION ALL SELECT 98 UNION ALL SELECT 99
        UNION ALL SELECT 100 UNION ALL SELECT 101 UNION ALL SELECT 102 UNION ALL SELECT 103
        UNION ALL SELECT 104 UNION ALL SELECT 105 UNION ALL SELECT 106 UNION ALL SELECT 107
        UNION ALL SELECT 108 UNION ALL SELECT 109 UNION ALL SELECT 110 UNION ALL SELECT 111
        UNION ALL SELECT 112 UNION ALL SELECT 113 UNION ALL SELECT 114 UNION ALL SELECT 115
    ) nums
    WHERE '2026-02-01'::date + n <= CURRENT_DATE
),

first_eq_cte AS (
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

-- single scan, tag each row to its date
eq_sip_all AS (
    SELECT
        cast(client_id as varchar) AS user_id,
        date(good_till_days_date)  AS txn_date
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ES'
      AND platform_name = 'system-sip'
      AND traded_qty > 0
      AND date(good_till_days_date) >= '2026-01-31'  -- 1 day before start for t-1 lookback
    GROUP BY 1, 2
),

etf_sip_all AS (
    SELECT
        cast(client_id as varchar) AS user_id,
        date(good_till_days_date)  AS txn_date
    FROM eq_summary.order_summary
    WHERE exch_instrument_type = 'ETF'
      AND platform_name = 'system-sip'
      AND traded_qty > 0
      AND date(good_till_days_date) >= '2026-01-31'  -- 1 day before start for t-1 lookback
    GROUP BY 1, 2
),

eq_flags AS (
    SELECT
        d.ref_date,
        t.user_id,
        MAX(CASE WHEN t1.user_id IS NOT NULL THEN 1 ELSE 0 END) AS has_t_minus_1,
        MAX(CASE WHEN tb.user_id IS NOT NULL THEN 1 ELSE 0 END) AS has_before_t_minus_1
    FROM day_series d
    JOIN eq_sip_all t  ON t.txn_date = d.ref_date
    LEFT JOIN eq_sip_all t1 ON t.user_id = t1.user_id
        AND t1.txn_date = dateadd(day, -1, d.ref_date)
    LEFT JOIN eq_sip_all tb ON t.user_id = tb.user_id
        AND tb.txn_date < dateadd(day, -1, d.ref_date)
    GROUP BY 1, 2
),

etf_flags AS (
    SELECT
        d.ref_date,
        t.user_id,
        MAX(CASE WHEN t1.user_id IS NOT NULL THEN 1 ELSE 0 END) AS has_t_minus_1,
        MAX(CASE WHEN tb.user_id IS NOT NULL THEN 1 ELSE 0 END) AS has_before_t_minus_1
    FROM day_series d
    JOIN etf_sip_all t  ON t.txn_date = d.ref_date
    LEFT JOIN etf_sip_all t1 ON t.user_id = t1.user_id
        AND t1.txn_date = dateadd(day, -1, d.ref_date)
    LEFT JOIN etf_sip_all tb ON t.user_id = tb.user_id
        AND tb.txn_date < dateadd(day, -1, d.ref_date)
    GROUP BY 1, 2
),

all_sip_t_day AS (
    SELECT ref_date, user_id FROM eq_flags
    UNION
    SELECT ref_date, user_id FROM etf_flags
)

SELECT
    COALESCE(eq.ref_date, etf.ref_date)                                                                                        AS date,

    -- TOTAL
    COUNT(DISTINCT a.user_id)                                                                                                  AS total_sip_users,
    COUNT(DISTINCT eq.user_id)                                                                                                 AS total_eq_sip_users,
    COUNT(DISTINCT etf.user_id)                                                                                                AS total_etf_sip_users,

    -- EQ SIP
    COUNT(DISTINCT CASE WHEN f_eq.first_sip_date = eq.ref_date              THEN eq.user_id END)                              AS eq_new,
    COUNT(DISTINCT CASE WHEN eq.has_t_minus_1 = 1                           THEN eq.user_id END)                              AS eq_retain,
    COUNT(DISTINCT CASE WHEN eq.has_before_t_minus_1 = 1
                         AND eq.has_t_minus_1 = 0                           THEN eq.user_id END)                              AS eq_activation,

    -- ETF SIP
    COUNT(DISTINCT CASE WHEN f_etf.etf_sip_first_dt = etf.ref_date         THEN etf.user_id END)                             AS etf_new,
    COUNT(DISTINCT CASE WHEN etf.has_t_minus_1 = 1                          THEN etf.user_id END)                             AS etf_retain,
    COUNT(DISTINCT CASE WHEN etf.has_before_t_minus_1 = 1
                         AND etf.has_t_minus_1 = 0                          THEN etf.user_id END)                             AS etf_activation

FROM eq_flags eq
FULL OUTER JOIN etf_flags etf
    ON eq.ref_date = etf.ref_date AND eq.user_id = etf.user_id
LEFT JOIN first_eq_cte f_eq        ON eq.user_id  = f_eq.user_id
LEFT JOIN etf_sip_first_cte f_etf  ON etf.user_id = f_etf.user_id
LEFT JOIN all_sip_t_day a
    ON a.ref_date = COALESCE(eq.ref_date, etf.ref_date)
    AND a.user_id = COALESCE(eq.user_id,  etf.user_id)
GROUP BY 1
ORDER BY 1;
