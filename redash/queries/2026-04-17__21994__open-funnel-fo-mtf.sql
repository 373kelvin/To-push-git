-- Redash query export
-- id: 21994
-- name: open funnel fo , mtf
-- created_at: 2026-04-17T10:17:49.780Z
-- updated_at: 2026-04-17T10:18:02.707Z
-- tags: (none)
-- categories: funnel, mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select 
  signup_month

-- FNO Funnel
, count(distinct user_id)                                          as total_users
, count(distinct case when fo_segment_select_dt is not null 
        then user_id end)                                          as fo_segment_selected
, count(distinct case when fo_readiness_date is not null 
        then user_id end)                                          as fo_ir_ready
, count(distinct case when fo_first_trade_date is not null 
        then user_id end)                                          as fo_first_trade

-- MTF Funnel
, count(distinct case when mtf_segment_select_dt is not null 
        then user_id end)                                          as mtf_segment_selected
, count(distinct case when mtf_readiness_date is not null 
        then user_id end)                                          as mtf_ir_ready
, count(distinct case when mtf_first_trade_date is not null 
        then user_id end)                                          as mtf_first_trade

from analytics_team.test_ob_data_prep_temp_with_workflow_lk1
group by 1
order by 1
