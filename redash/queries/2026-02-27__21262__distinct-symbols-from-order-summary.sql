-- Redash query export
-- id: 21262
-- name: Distinct symbols from order summary
-- created_at: 2026-02-27T10:48:57.560Z
-- updated_at: 2026-02-27T10:59:18.866Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select 'ALL'
union
(select distinct symbol from eq_summary.order_summary 
where product = 'F')
order by 1
