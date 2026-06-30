-- Redash query export
-- id: 21584
-- name: free brokerage details part 3
-- created_at: 2026-03-24T07:45:14.306Z
-- updated_at: 2026-03-24T07:45:14.306Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select * from free_brokerage_details_temp
where rnk>=600001
and rnk<=900000
