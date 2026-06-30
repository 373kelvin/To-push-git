-- Redash query export
-- id: 22884
-- name: New Query
-- created_at: 2026-06-04T11:14:14.014Z
-- updated_at: 2026-06-04T11:14:14.014Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- check overlap between existing data and what CSV will bring in
SELECT * 
FROM analytics_team.ra_performace_data
--WHERE sent_date BETWEEN '2026-01-01' AND '2026-06-03'
