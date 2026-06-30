-- Redash query export
-- id: 21520
-- name: missed brokerage for ir_ready> 1 sep 25
-- created_at: 2026-03-19T12:28:35.401Z
-- updated_at: 2026-03-20T04:29:26.508Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select a.client_id ,ir_ready_date,  class_brokerage , total_brokerage_30d as total_brokerage_30d_calculated ,fno_brokerage_30d , int_brokerage_30d, eq_brokerage_30d ,
 total_orders, total_orders_30d ,fno_orders_30d, int_orders_30d , eq_orders_30d,
 total_turnover_30d, fno_turnover_30d, int_turnover_30d , eq_turnover_30d

from
(select client_id , ir_ready_date , 
count(distinct exch_order_no) as total_orders , 

count(distinct case when  date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then exch_order_no end) as total_orders_30d,

count(case when product_flag = 'FNO'  and date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then exch_order_no end )  as fno_orders_30d ,

count(case when product_flag = 'Intraday'  and date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then exch_order_no end )  as int_orders_30d,

count(case when product_flag = 'Delivery'  and date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then exch_order_no end )  as eq_orders_30d,

sum(case when  date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then brokerage end )  as total_brokerage_30d ,

sum(case when product_flag = 'FNO'  and date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then brokerage end )  as fno_brokerage_30d ,

sum(case when product_flag = 'Intraday'  and date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then brokerage end )  as int_brokerage_30d,

sum(case when product_flag = 'Delivery'  and date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then brokerage end )  as eq_brokerage_30d,

sum( case when  date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then turnover end) as total_turnover_30d,

sum(case when product_flag = 'FNO'  and date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then turnover end )  as fno_turnover_30d ,

sum(case when product_flag = 'Intraday'  and date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then turnover end )  as int_turnover_30d,

sum(case when product_flag = 'Delivery'  and date(order_date)>= ir_ready_date::date
and date(order_date)<= ir_ready_date::date + INTERVAL '30 days' then turnover end )  as eq_turnover_30d






from

(SELECT
    a.ir_ready::date AS ir_ready_date,
    e.client_id,
    p.bkge_plan as plan_id,
    e.exch_order_no,
    CASE 
        WHEN e.segment = 'D' THEN 'FNO'
        WHEN e.segment = 'E' AND e.product IN ('I','B','V') THEN 'Intraday'
        WHEN e.segment = 'E' AND e.product NOT IN ('I','B','V') THEN 'Delivery'
    END                                                                 AS product_flag,
    e.instrument,
    e.good_till_days_date::date                                         AS order_date,
    COALESCE(e.traded_qty,0) * COALESCE(e.avg_traded_price,0)          AS turnover,

    -- ===== BROKERAGE CALCULATION =====
    CASE
        -- Options: flat ₹20 per order
        WHEN e.instrument IN ('OPTSTK','OPTIDX')
            THEN 20

        -- Futures: ₹20 or 0.02% whichever is lower
        WHEN e.instrument IN ('FUTSTK','FUTIDX')
            THEN LEAST(20, (COALESCE(e.traded_qty,0) * COALESCE(e.avg_traded_price,0)) * 0.0002)

        -- Intraday Equity: ₹20 or 0.05% whichever is lower
        WHEN e.segment = 'E' AND e.product IN ('I','B','V')
            THEN LEAST(20, (COALESCE(e.traded_qty,0) * COALESCE(e.avg_traded_price,0)) * 0.0005)

        -- Delivery Equity: ₹20 or 2.5% whichever is lower
        WHEN e.segment = 'E' AND e.product NOT IN ('I','B','V')
            THEN LEAST(20, (COALESCE(e.traded_qty,0) * COALESCE(e.avg_traded_price,0)) * 0.025)

        ELSE 0 END AS brokerage

FROM analytics_team.user_wise_onboarding a
JOIN eq_summary.order_summary e
    ON e.client_id = a.user_id::varchar
    
LEFT JOIN (
    SELECT DISTINCT user_id, plan_id AS bkge_plan
    FROM (
        SELECT party_code, plan_id 
        FROM dbo.client_brokerage_profile
        WHERE to_date LIKE '2049%'
    ) a
    JOIN (
        SELECT user_id, equity_ucc 
        FROM mf_paytmmoney.user_onboarding_details
    ) b ON a.party_code = b.equity_ucc
) p ON p.user_id = a.user_id


--WHERE a.user_id = 270669836
where date(ir_ready_date) >= '2025-09-01' and order_date is not null
  AND e.traded_qty > 0
  and plan_id != 'D00-I00-F00'
ORDER BY e.good_till_days_date::date
)


group by 1,2

)as a

left join ( select user_id, sum(total_brokerage) as class_brokerage from analytics_team.user_wise_brokerage_daily_v2 group by 1 ) b
on a.client_id = b.user_id






/*
====================================================
BROKERAGE RULES
====================================================
1. OPTIONS  (instrument IN ('OPTSTK','OPTIDX'))
   → Flat ₹20 per order

2. FUTURES  (instrument IN ('FUTSTK','FUTIDX'))
   → LEAST(₹20, 0.02% of turnover)
   → turnover = traded_qty * avg_traded_price

3. INTRADAY EQUITY  (segment='E' AND product IN ('I','B','V'))
   → LEAST(₹20, 0.05% of turnover)

4. DELIVERY EQUITY  (segment='E' AND product NOT IN ('I','B','V'))
   → LEAST(₹20, 2.5% of turnover)

product flag mapping:
   FNO      → segment = 'D'
   Intraday → segment = 'E' AND product IN ('I','B','V')
   Delivery → segment = 'E' AND product NOT IN ('I','B','V')
====================================================
*/
