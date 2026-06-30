-- Redash query export
-- id: 21279
-- name: New Query
-- created_at: 2026-03-02T12:29:27.671Z
-- updated_at: 2026-03-02T12:51:54.421Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select 
    a.user_id,
    first_trade_date,

    case 
        when datediff(month, first_trade_date::date, current_date) between 0 and 8
            then 'M' || datediff(month, first_trade_date::date, current_date)
            
        when datediff(month, first_trade_date::date, current_date) > 8
            then 'M8+'
            
    end as label,
    b.months as trade_month,
    b.ebu_base_type as ebu_type
   

from analytics_team.user_wise_onboarding a
left join analytics_team.ebu_base_mom_v2 b
on a.user_id = b.user_id 
where a.first_trade_date is not null
