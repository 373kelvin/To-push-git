-- Redash query export
-- id: 21583
-- name: free brokerage details part 2
-- created_at: 2026-03-24T07:40:34.237Z
-- updated_at: 2026-03-24T07:40:34.237Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select * from free_brokerage_details_temp
where rnk>=300001
and rnk<=600000
