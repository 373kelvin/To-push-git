-- Redash query export
-- id: 21115
-- name: USER TAG
-- created_at: 2026-02-17T11:21:15.032Z
-- updated_at: 2026-02-17T13:23:08.773Z
-- tags: (none)
-- categories: mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: label, user_tag, mtu_flag
select a.user_id , label , user_tag , CLTV_GT_100, mtu_flag , first_trade_date , Last_trade_date , last_active , funds from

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
 
where label in ({{ label }}) and user_tag in ({{user_tag}}) and mtu_flag in ({{mtu_flag}})
