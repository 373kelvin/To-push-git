-- Redash query export
-- id: 21611
-- name: New Query
-- created_at: 2026-03-25T07:28:30.933Z
-- updated_at: 2026-03-25T07:39:03.088Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
CREATE TABLE analytics_team.prt_calendar2   AS


select calnder_date, month ,day_of_week ,
case when order_date is not null then 1 
     when a.calender_date not in (
'2026-03-26',
'2026-03-31',
'2026-04-03',
'2026-04-14',
'2026-05-01',
'2026-05-28',
'2026-06-26',
'2026-09-14',
'2026-10-02',
'2026-10-20',
'2026-11-10',
'2026-11-24',
'2026-12-25'
    
    ) then 1 
    when  day_of_week is not in (6,0) then 1
    
    else 0
    end as is_trading_day,

from ( 
(select * from analytics_team.prt_calendar  ) a

left join (  
select distinct date(good_till_days_date) as order_date from eq_summary.order_summary 
where traded_qty>0) b 
on a.calender_date = b.order_date

)
