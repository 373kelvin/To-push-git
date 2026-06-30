-- Redash query export
-- id: 22616
-- name: AGENT QUERY : tnc_id 33 user duplicate check
-- created_at: 2026-05-20T09:44:20.772Z
-- updated_at: 2026-05-20T09:44:20.772Z
-- tags: agent, tnc, data-quality
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- description: Checks for duplicate user_id entries in mf_paytmmoney.user_tnc_accept for tnc_id = 33. Parameterised by start_date and end_date. Shows summary count and top duplicate users.
-- AGENT QUERY : tnc_id 33 user duplicate check
-- Checks if the same user accepted TnC id=33 more than once
-- Shows: total rows vs distinct users, and details of duplicated users

-- PART 1: Summary counts
SELECT
    'Summary' AS section,
    COUNT(*)                    AS total_rows,
    COUNT(DISTINCT user_id)     AS distinct_users,
    COUNT(*) - COUNT(DISTINCT user_id) AS duplicate_user_rows
FROM mf_paytmmoney.user_tnc_accept
WHERE tnc_id = 33
  AND id >= 214000000
  AND DATE(created_at) BETWEEN '{{start_date}}' AND '{{end_date}}'

UNION ALL

-- PART 2: Users who appear more than once — with their acceptance pattern
SELECT
    'Duplicates' AS section,
    acceptance_count            AS total_rows,
    0                           AS distinct_users,
    days_between                AS duplicate_user_rows
FROM (
    SELECT
        user_id,
        COUNT(*)                                                        AS acceptance_count,
        DATEDIFF('day', MIN(DATE(created_at)), MAX(DATE(created_at)))   AS days_between
    FROM mf_paytmmoney.user_tnc_accept
    WHERE tnc_id = 33
      AND id >= 214000000
      AND DATE(created_at) BETWEEN '{{start_date}}' AND '{{end_date}}'
    GROUP BY user_id
    HAVING COUNT(*) > 1
) dupes
ORDER BY total_rows DESC
LIMIT 50
