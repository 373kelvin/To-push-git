-- Redash query export
-- id: 20945
-- name: New Query
-- created_at: 2026-02-04T07:03:00.418Z
-- updated_at: 2026-02-04T07:12:16.337Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 19
SELECT 'ONLY_IN_54' AS type, COUNT(*) AS users
FROM (
  SELECT DISTINCT user_id FROM analytics_team._54
  EXCEPT
  SELECT DISTINCT client_id FROM analytics_team.abcd_score_query
)

UNION ALL

SELECT 'ONLY_IN_SCORE_TABLE', COUNT(*)
FROM (
  SELECT DISTINCT client_id FROM analytics_team.abcd_score_query
  EXCEPT
  SELECT DISTINCT user_id FROM analytics_team._54
);
