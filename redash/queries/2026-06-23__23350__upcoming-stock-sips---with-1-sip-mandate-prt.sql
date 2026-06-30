-- Redash query export
-- id: 23350
-- name: Upcoming Stock SIPs - with >1 SIP (mandate) prt
-- created_at: 2026-06-23T11:26:31.323Z
-- updated_at: 2026-06-23T11:26:55.060Z
-- tags: (none)
-- categories: mf, payments
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select * from 
(select CLIENT_ID,symbol_name, FREQUENCY, SIP_DAY, SIP_DATE,paytm_scrip_id,amount,a.STATUS,qty,created_at,invest_type,
row_number() over(partition by  CLIENT_ID order by created_at desc) as rnk,
--date(getdate())+5 as dates,
sips,avg_bc_close,

sum((case when invest_type='QUANTITY' then qty*avg_bc_close else amount end)) over(partition by CLIENT_ID) as Actual_SIP_amount,
d.status as mandate_status,
date(d.updated_at) as mandate_date,
d.state as mandate_state,
e.first_trade_dt,
e.last_trade_dt




from 
(select CLIENT_ID, FREQUENCY, SIP_DAY, SIP_DATE,paytm_scrip_id,amount,STATUS,qty,created_at,invest_type,
row_number() over(partition by  CLIENT_ID order by created_at desc) as rnk,
--date(getdate())+5 as dates,
count(paytm_scrip_id) over(partition by CLIENT_ID) as sips
from  eq_fo.sip_instruction
where (upper(SIP_DAY)=upper(to_char(date(getdate())+1,'day')) or SIP_DATE=to_char(date(getdate())+1,'dd'))
AND STATUS='ACTIVE'
order by CLIENT_ID desc
) a

left join

(
            SELECT id, symbol_name,symbol,isin from bodatadb.equity_scrip_master
            UNION ALL
            SELECT DISTINCT id, symbol_name,symbol,isin from bodatadb.etf_scrip_master
            UNION ALL
            SELECT DISTINCT id, symbol_name,symbol,isin from bodatadb.reit_scrip_master
            UNION ALL
            SELECT DISTINCT id, symbol_name,symbol, isin from bodatadb.invit_scrip_master
            UNION ALL
            SELECT DISTINCT id, symbol_name,symbol,isin from bodatadb.bond_scrip_master
    ) b
on a.paytm_scrip_id = b.id

left join

(
    SELECT 
        tckrsymb,
        AVG(clspric) AS avg_bc_close
    FROM analytics_team.bhav_copy_eod
    WHERE src IN ('NSE', 'BSE')
    GROUP BY 1
) c
on b.symbol=c.tckrsymb
left join
(select user_id,
status,
updated_at,
state
 from 
(
SELECT  DISTINCT user_id::varchar,
        status,
        updated_at,
        state,
        mandate_id, 
        row_number() over(partition by user_id order by updated_at desc) as rnk
FROM pm_mandates.mandate_entity 
WHERE client_origin = 22 
AND mandate_sub_type = 'UPI'
AND is_delete = 0 
AND bank_id IS NOT NULL
) where rnk=1 
-- and status='SUCCESS'
) d
on a.CLIENT_ID=d.user_id


left join
(
    select
        user_id::varchar,
        min(order_date) as first_trade_dt,
        max(order_date) as last_trade_dt
    from analytics_team.user_wise_orders_daily_v2
    group by 1
) e
on a.CLIENT_ID = e.user_id

)



where sips>1 and rnk=1 and Actual_SIP_amount is not null 
-- and mandate is null
