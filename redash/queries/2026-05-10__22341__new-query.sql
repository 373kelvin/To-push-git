-- Redash query export
-- id: 22341
-- name: New Query
-- created_at: 2026-05-10T01:06:40.407Z
-- updated_at: 2026-05-10T01:16:36.962Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH base AS (
    SELECT
        DATE(sauda_date) AS trade_date,
        party_code,
        scrip_cd,
        curr_cl_rate,
        SUM(qty) AS total_qty
    FROM dbo.tbl_mtf_data
    WHERE DATE(sauda_date) >= DATEADD(day,-30,CURRENT_DATE)
    GROUP BY 1,2,3,4
),
user_aum_daily AS (
    SELECT
        trade_date,
        party_code,
        SUM(curr_cl_rate * total_qty) AS mtf_aum
    FROM base
    GROUP BY 1,2
),
ranked_daily AS (
    SELECT
        trade_date,
        party_code,
        mtf_aum,
        NTILE(10) OVER (PARTITION BY trade_date ORDER BY mtf_aum DESC) AS decile
    FROM user_aum_daily
)
SELECT
    trade_date,
    COUNT(DISTINCT party_code)                                                                        AS total_traders,
    COUNT(DISTINCT CASE WHEN decile = 1 THEN party_code END)                                         AS top_10pct_users,
    ROUND(SUM(CASE WHEN decile = 1 THEN mtf_aum END), 2)                                            AS top_10pct_aum,
    ROUND(SUM(mtf_aum), 2)                                                                           AS total_aum,
    ROUND(100.0 * SUM(CASE WHEN decile = 1 THEN mtf_aum END) / NULLIF(SUM(mtf_aum), 0), 2)         AS top_10pct_concentration
FROM ranked_daily
GROUP BY 1
ORDER BY 1 DESC;
