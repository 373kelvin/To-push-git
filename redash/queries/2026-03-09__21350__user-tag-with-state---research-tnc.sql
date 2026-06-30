-- Redash query export
-- id: 21350
-- name: USER TAG WITH STATE - RESEARCH TNC
-- created_at: 2026-03-09T06:47:52.979Z
-- updated_at: 2026-03-09T09:32:17.861Z
-- tags: (none)
-- categories: mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: label, user_tag, mtu_flag, state, research_tnc_flag
select a.user_id , label , user_tag , CLTV_GT_100, mtu_flag , state, first_trade_date , Last_trade_date , last_active , funds ,

CASE WHEN f.user_id IS NOT NULL THEN 1 ELSE 0 END AS research_tnc_flag
from 
(select  
    distinct user_id,

    
 

    case 
    when datediff(month, last_trade_date, current_date) >= 12 
        then 'dormant'
        
        when datediff(month, first_trade_date, current_date) between 0 and 24 
             then 'M' || datediff(month, first_trade_date, current_date)
        when datediff(month, first_trade_date, current_date) > 24 
             then 'M24+'
    end as label,
    
    
    case 
    when fo_orders >0 then 'fo'
    when (mtf_orders_90d  >0 or mtf_orders_after_90d  >0) then 'mtf'
    else 'eq'
    end as user_tag,
    
    case 
    when to_char(last_trade_date, 'yyyy-mm') = to_char(current_date, 'yyyy-mm')
    then 1
    else 0 
    end as mtu_flag,
    
    -- case
    -- when f.user_id is not null then 1
    -- else 0
    -- end as research_tnc_flag,
    
    
    
    
    
    first_trade_date,
    last_trade_date
    
from analytics_team.ever_traded_users_behavoiour4
) a 

left join (
  
  select user_id , 
  case when 
   CLTV > 100
   then 1
   else 0
   end as CLTV_GT_100
   
   from
   
   
  (   select user_id ,
  
      sum(total_brokerage) as CLTV 
      from analytics_team.user_wise_brokerage_daily_v2
      group by 1 
  )
 
)  b  on a.user_id::varchar= b.user_id::varchar 

left join 
(
 select a.user_id , date(max(activity_date)) as last_active
 from  analytics_team.ever_traded_users_behavoiour4 a
 left join pf_analytics.user_activity_track b
 on a.user_id::varchar = b.user_id::varchar 
 group by 1

) c on a.user_id::varchar = c.user_id::varchar 

left join 
 (
   
 
select user_id , vdt_running_bal as funds  
from 

(select ucc , vdt_running_bal from 

(select ucc, vdt_running_bal ,row_number() over (
  partition by ucc 
  order by vdt desc , sno desc 
) as rn
from dbo.ledger_staging_new 

)

where rn =1
) a left join mf_paytmmoney.user_onboarding_details b on a.ucc = b.equity_ucc

 
 ) d on a.user_id::varchar = d.user_id::varchar
 
 left join
 (select distinct user_id, lower(state) as state from user_dob_gender_details) e on a.user_id::varchar = e.user_id
 
 left join (select distinct user_id from mf_paytmmoney.user_tnc_accept
 WHERE tnc_id = '28')f on a.user_id::varchar = f.user_id
 
where label in ({{ label }}) and user_tag in ({{user_tag}}) and mtu_flag in ({{mtu_flag}}) and state in ({{ state }}) and research_tnc_flag in ({{ research_tnc_flag }})
