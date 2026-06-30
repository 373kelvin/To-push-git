-- Redash query export
-- id: 22404
-- name: New Query
-- created_at: 2026-05-12T16:45:51.949Z
-- updated_at: 2026-05-12T17:16:59.205Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select prev.trade_dt as lmtd_dt
from ( select * from 

analytics_team.prt_trading_days_rnk 
where date_trunc(trade_dt)) cur

join analytics_team.prt_trading_days_rnk prev
  on prev.rnk = cur.rnk
 --and prev.mnth = dateadd(month, -1, cur.mnth)
--where cur.trade_dt = current_date-1;

--select * from analytics_team.prt_trading_days_rnk

with last_two_month (select *
from analytics_team.prt_trading_days_rnk
where trade_dt >= dateadd(month, -1, date_trunc('month', current_date))
  and trade_dt <  dateadd(month, 1, date_trunc('month', current_date))
  )
select * from last_two_month cur
join last_two_month prev
on cur.rnk = prev.rnk



select max(trade_dt) from  (  WITH last_two_month AS (
    SELECT *
    FROM analytics_team.prt_trading_days_rnk
    WHERE trade_dt >= dateadd(month, -1, date_trunc('month', current_date))
      AND trade_dt <  dateadd(month, 1, date_trunc('month', current_date))
)
SELECT *
FROM last_two_month cur
JOIN last_two_month prev
  ON cur.rnk = prev.rnk
  where cur.mnth= to_char(dateadd(month , -1 , date(prev.mnth ||  '-01')),'yyyy-mm')
  )
