-- Redash query export
-- id: 20941
-- name: New Query
-- created_at: 2026-02-04T05:02:37.831Z
-- updated_at: 2026-02-06T06:17:06.007Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_name = 'user_wise_onboarding'
  AND table_schema = 'analytics_team';
