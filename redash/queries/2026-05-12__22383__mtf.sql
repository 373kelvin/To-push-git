-- Redash query export
-- id: 22383
-- name: MTF
-- created_at: 2026-05-12T06:38:20.152Z
-- updated_at: 2026-05-12T06:40:02.807Z
-- tags: (none)
-- categories: mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select 
        --'overall' as tag, 
        count(distinct NPT_client_id) as user,
        count(distinct NPT_CUSTOM_SYMBOL) as symbol_count,
        sum(NPT_NET_QTY) as total_quantity,
        sum(NPT_NET_val ) as total_net_value
    from eq_mo_oms.net_position_table
    where NPT_NET_QTY > 0
      and NPT_Prod_id = 'F'
