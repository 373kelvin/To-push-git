-- Redash query export
-- id: 21582
-- name: free brokerage details part 1
-- created_at: 2026-03-24T07:36:23.128Z
-- updated_at: 2026-03-24T07:39:09.738Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--select count(*) , max(rnk) from free_brokerage_details_temp
select * from free_brokerage_details_temp
where rnk>=1 
and rnk<=300000
