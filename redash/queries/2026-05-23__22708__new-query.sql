-- Redash query export
-- id: 22708
-- name: New Query
-- created_at: 2026-05-23T09:38:08.711Z
-- updated_at: 2026-05-23T09:38:08.711Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select  client_id, 
(case when sub_product = 'Intraday' and etf_flag = 1 then orders end ) as etf_INT 
             when sub_product = 'Intraday' and etf_flag = 0 then orders ) as  non_etf_INT
             when sub_product = 'Delivery' and etf_flag = 1 then orders ) as etf_Delivery
             when sub_product = 'Delivery' and etf_flag = 0 then orders ) as non_etf_INT 
             when sub_product = 'MTF'      and etf_flag = 1 then orders ) as etf_MTF
             when sub_product = 'MTF'      and etf_flag = 0 then orders ) as  non_etf_MTF
             when sub_product = 'T5' and etf_flag = 1 then orders ) as etf_T5
             when sub_product = 'T5' and etf_flag = 0 then non_etf_T5
             when sub_product = 'FNO'       then 'FNO'
 end) as product_wise           
             
select distinct sub_product, etf_flag , platform , investment_idea_flag  from public.pml_product_orders_brokerage_table
