-- Redash query export
-- id: 21378
-- name: user  share holding  data
-- created_at: 2026-03-11T08:00:50.859Z
-- updated_at: 2026-03-11T09:24:19.555Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: isin
SELECT user_id , a.isin , custom_symbol as company_name ,count_of_shares , avg_share_price FROM (

    (SELECT 
        user_id,
        isin,
        holding_quantity AS count_of_shares,
        cost_price AS avg_share_price
        
    FROM 
        analytics_team.rms_client_security_limit_master a

    WHERE isin IN ( {{ isin }} )
    AND holding_quantity > 0
        
) a 

left join ( select isin , custom_symbol from 
(select distinct isin, custom_symbol , max(good_till_days_date) as dt , ROW_NUMBER() over (partition by isin order by dt desc  ) as rn
from eq_summary.order_summary
group by isin , custom_symbol) 
where rn = 1 )b 

on a.isin = b.isin 

)

ORDER BY company_name, count_of_shares DESC

--'INE758E01017','INE205A01025','INE669E01016','INE267A01025'
