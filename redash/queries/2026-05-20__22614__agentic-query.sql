-- Redash query export
-- id: 22614
-- name: agentic query
-- created_at: 2026-05-20T09:37:40.613Z
-- updated_at: 2026-05-20T09:37:40.613Z
-- tags: agentic, user_tnc_accept, performance, id-range-map
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 18
-- description: Weekly id-range reference map for mf_paytmmoney.user_tnc_accept (Feb–May 2026). Since this table has no index on created_at or tnc_id (197M rows, 65GB), filtering by date causes full table scans that time out. The id column is AUTO_INCREMENT and perfectly sequential with created_at, so using id BETWEEN as a proxy for date ranges allows MySQL to use the PRIMARY KEY index and scan only the relevant rows.

How to use: Find your week below, copy the min_id and max_id, then add them to your query:
  WHERE tnc_id = X
    AND id BETWEEN <min_id> AND <max_id>
    AND DATE(created_at) BETWEEN '<start>' AND '<end>'

The id BETWEEN does the heavy lifting via PK index. The DATE() filter then gives exact results.
-- Weekly id-range reference map for mf_paytmmoney.user_tnc_accept
-- Feb 2026 to May 20 2026
-- Use id BETWEEN to leverage the PRIMARY KEY index and avoid full table scans
-- Each week: scan only ~1-2M rows instead of 197M

SELECT week_num, week_start, week_end, min_id, max_id, approx_rows
FROM (
    SELECT  1 AS week_num, '2026-02-02' AS week_start, '2026-02-08' AS week_end, 202650000 AS min_id, 203699999 AS max_id, '~1.05M' AS approx_rows
    UNION ALL SELECT  2, '2026-02-09', '2026-02-15', 203700000, 204749999, '~1.05M'
    UNION ALL SELECT  3, '2026-02-16', '2026-02-22', 204750000, 205799999, '~1.05M'
    UNION ALL SELECT  4, '2026-02-23', '2026-03-01', 205800000, 206849999, '~1.05M'
    UNION ALL SELECT  5, '2026-03-02', '2026-03-08', 206850000, 207999999, '~1.15M'
    UNION ALL SELECT  6, '2026-03-09', '2026-03-15', 208000000, 209099999, '~1.1M'
    UNION ALL SELECT  7, '2026-03-16', '2026-03-22', 209100000, 210149999, '~1.05M'
    UNION ALL SELECT  8, '2026-03-23', '2026-03-29', 210150000, 211199999, '~1.05M'
    UNION ALL SELECT  9, '2026-03-30', '2026-04-05', 211200000, 212249999, '~1.05M'
    UNION ALL SELECT 10, '2026-04-06', '2026-04-12', 212250000, 213999999, '~1.75M'
    UNION ALL SELECT 11, '2026-04-13', '2026-04-19', 214000000, 215749999, '~1.75M'
    UNION ALL SELECT 12, '2026-04-20', '2026-04-26', 215750000, 217499999, '~1.75M'
    UNION ALL SELECT 13, '2026-04-27', '2026-05-03', 217500000, 219199999, '~1.7M'
    UNION ALL SELECT 14, '2026-05-04', '2026-05-10', 219200000, 220899999, '~1.7M'
    UNION ALL SELECT 15, '2026-05-11', '2026-05-17', 220900000, 222707999, '~1.8M'
    UNION ALL SELECT 16, '2026-05-18', '2026-05-20', 222708000, 222905074, '~197K'
) weekly_map
ORDER BY week_num;

-- ─────────────────────────────────────────────────────────────────
-- EXAMPLE: Count distinct users who accepted tnc_id=33 in a given week
-- Replace the id BETWEEN values from the map above for your week
-- ─────────────────────────────────────────────────────────────────
-- SELECT COUNT(DISTINCT user_id) AS users
-- FROM mf_paytmmoney.user_tnc_accept
-- WHERE tnc_id = 33
--   AND id BETWEEN 220900000 AND 222707999   -- Week 15: May 11-17
--   AND DATE(created_at) BETWEEN '2026-05-11' AND '2026-05-17';
