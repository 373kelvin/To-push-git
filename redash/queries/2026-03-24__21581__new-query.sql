-- Redash query export
-- id: 21581
-- name: New Query
-- created_at: 2026-03-24T07:36:23.117Z
-- updated_at: 2026-03-24T07:36:23.117Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
--select count(*) , max(rnk) from free_brokerage_details_temp
select * from free_brokerage_details_temp
where rnk>=1 
and rnk<=300000
