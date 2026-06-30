-- Redash query export
-- id: 21079
-- name: Closed Funnel
-- created_at: 2026-02-14T09:26:19.580Z
-- updated_at: 2026-02-14T09:26:46.688Z
-- tags: (none)
-- categories: onboarding, funnel
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select opt_in_date::date as dt,  count (distinct user_id) as OPTins ,
count (distinct case when 
        to_char(date(opt_in_date), 'yyyy-mm') = to_char(date(ir_initiation_date), 'yyyy-mm')
        then user_id
        end ) as ir_initiation ,
        
count (distinct case when 
        to_char(date(opt_in_date), 'yyyy-mm') = to_char(date(all_docs_verfied), 'yyyy-mm')
        then user_id
        end ) as doc_verified ,
        
count (distinct case when 
        to_char(date(opt_in_date), 'yyyy-mm') = to_char(date(esign_date), 'yyyy-mm')
        then user_id
        end ) as esign,

        
count (distinct case when 
        to_char(date(opt_in_date), 'yyyy-mm') = to_char(date(ir_ready), 'yyyy-mm')
        then user_id
        end ) as ir ,
        
count (distinct case when 
        to_char(date(opt_in_date), 'yyyy-mm') = to_char(date(funds_add_date), 'yyyy-mm')
        then user_id
        end ) as fund_added ,
        
count (distinct case when 
        to_char(date(opt_in_date), 'yyyy-mm') = to_char(date(first_trade_date), 'yyyy-mm')
        then user_id
        end ) as first_trade


        


from analytics_team.user_wise_onboarding
where opt_in_date between '2025-12-01 00:00:00' and '2025-12-31 23:59:59'
group by 1
order by 1 desc
