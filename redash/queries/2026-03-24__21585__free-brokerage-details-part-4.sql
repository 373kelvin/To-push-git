-- Redash query export
-- id: 21585
-- name: free brokerage details part 4
-- created_at: 2026-03-24T07:46:54.490Z
-- updated_at: 2026-03-24T07:46:54.490Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select * from free_brokerage_details_temp
where rnk>=900001
