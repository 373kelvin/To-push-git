-- Redash query export
-- id: 21212
-- name: unpledged data ( NOT MY )
-- created_at: 2026-02-24T04:15:21.380Z
-- updated_at: 2026-02-24T04:15:21.380Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with pledge_request_base as (
SELECT  to_char(created_time,'YYYY-MM') as monthly,
        count(distinct client_id) as unique_users_who_pledged
from eq_fo_margin_pledge.PLEDGE_REQUEST 
WHERE internal_status=7 
group by 1
order by 1 desc
),

pledged_isin as (
SELECT  to_char(created_time,'YYYY-MM') as monthly,
        count(isin) as total_pledge_requests_raised_isin,
        count(isin) * 10 as Pledge_Revenue,
        sum(value) as pledged_collateral
from eq_fo_margin_pledge.PLEDGE_TRANSACTION 
where  internal_isin_status =7
group by 1
order by 1 desc
),

unpledged_isin as (
select  to_char(created_time,'YYYY-MM') as monthly,
        count(distinct ISIN) as total_unpledge_requests_raised_isin,
        count(isin) * 10 as unpledge_Revenue,
        sum(UNPLEDGED_VALUE) as unpledged_collateral
from eq_fo_margin_pledge.UNPLEDGE_ISIN_TRANSACTION
where STATUS = 3
group by 1
order by 1 desc
)





select  a.monthly,
        a.unique_users_who_pledged,
        b.total_pledge_requests_raised_isin,
        c.total_unpledge_requests_raised_isin,
        c.unpledge_Revenue,
        a.unique_users_who_pledged * 0.5 * 2 * 13.5 as trades_estimation,
        b.Pledge_Revenue,
        COALESCE(c.unpledge_Revenue, 0) + COALESCE(b.Pledge_Revenue, 0) AS overall_revenue,
        b.pledged_collateral,
        c.unpledged_collateral,
        COALESCE(b.pledged_collateral, 0) + COALESCE(c.unpledged_collateral, 0) AS total_active_collateral
        
from      pledge_request_base as a
LEFT JOIN pledged_isin        as b on a.monthly = b.monthly
LEFT JOIN unpledged_isin      as c on a.monthly = c.monthly
ORDER BY 1 desc
