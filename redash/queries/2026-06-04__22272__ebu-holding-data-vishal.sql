-- Redash query export
-- id: 22272
-- name: EBU HOLDING DATA ( Vishal )
-- created_at: 2026-05-07T06:15:11.045Z
-- updated_at: 2026-06-04T09:07:44.099Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select 
    a.user_id,
    a.isin,
    c.custom_symbol as company_name,
    a.holding_quantity as count_of_shares,
    a.cost_price as avg_share_price
    

    --DENSE_RANK() OVER (
      --  ORDER BY a.user_id
    --) AS user_rank

from analytics_team.rms_client_security_limit_master a



left join (

    select 
        isin,
        custom_symbol
    from (

        select 
            isin,
            custom_symbol,
            max(good_till_days_date) as dt,
            row_number() over (
                partition by isin 
                order by max(good_till_days_date) desc
            ) as rn

        from eq_summary.order_summary
        group by isin, custom_symbol

    ) t

    where rn = 1

) c
    on a.isin = c.isin
    
   limit 900000


--QUALIFY user_rank BETWEEN 1 AND 50000
--QUALIFY user_rank BETWEEN 500001 AND 1000000
--QUALIFY user_rank  >1000000
;
