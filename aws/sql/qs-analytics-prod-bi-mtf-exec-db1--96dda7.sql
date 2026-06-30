-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mtf_exec_db1
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mtf_exec_db1
-- fetched_at: 2026-06-30 04:19:32
--
drop table analytics_team.mtf_exec_db1;
select * into analytics_team.mtf_exec_db1 from
(with
sep_cte as
(select a.months, trade_days, calendar_days from
(select to_char(date(dates), 'yyyy-mm') as months, 
       count(distinct dates) as trade_days
from
(select distinct date(good_till_days_date) as dates
from eq_summary.order_summary
where traded_qty > 0 and to_char(dates, 'yyyy-mm') = '2025-10')
group by 1) a

left join

(select to_char(date(opt_in_date), 'yyyy-mm') as months, 
 count(distinct date(opt_in_date)) as calendar_days
from analytics_team.user_wise_onboarding
where to_char(date(opt_in_date), 'yyyy-mm') = '2025-10'
group by 1) b on a.months = b.months),

book_cte as(
with cte_net_value AS (
    SELECT
        sauda_date,
        COUNT(DISTINCT user_id) AS users,
        SUM(total_net_value)::float/10000000 as total_net_value_in_cr
    FROM (
        SELECT
            nPT_client_id::VARCHAR AS user_id,
            DATE(npt_archived_date) AS sauda_date,
            SUM(nPT_NET_val * -1) AS total_net_value
        FROM eq_mo_oms.net_position_table_archive
        WHERE
            nPT_NET_QTY > 0
            AND nPT_Prod_id = 'F'
        GROUP BY 1, 2
    )
    GROUP BY 1
),
cte_funded_amount AS (
    SELECT
        sauda_date,
        SUM(mtfledbal) AS funded_amount,
        SUM(mtfledbal)::float/10000000 AS funded_amount_in_cr
    FROM (
        SELECT
            DATE(sauda_date) AS sauda_date,
            mtfledbal,
            ROW_NUMBER() OVER (PARTITION BY party_code, sauda_date ORDER BY sno DESC) AS rnk
        FROM dbo.tbl_mtf_data
    ) a
    WHERE rnk = 1
    GROUP BY 1
)

SELECT
    sauda_date,
    funded_amount_in_cr,
    total_net_value_in_cr
FROM (
    SELECT
        a.sauda_date,
        b.funded_amount_in_cr,
        a.total_net_value_in_cr,
        ROW_NUMBER() OVER (PARTITION BY TO_CHAR(a.sauda_date, 'YYYY-MM') ORDER BY a.sauda_date DESC) AS rnk
    FROM cte_net_value a
    LEFT JOIN cte_funded_amount b
        ON a.sauda_date = b.sauda_date
)
WHERE rnk = 1)

(
select 1 as "sno", 'Gross Book' as "parameter", 'Crores' as "unit", 
q4_25 as last_2q, q1_26 as last_q, jul_25 as last_2m, aug_25 as last_m, sep_25 as current_m

from

(select total_net_value_in_cr as q4_25 from book_cte where sauda_date like '2025-06%')

left join

(select total_net_value_in_cr*-1 as q1_26 from book_cte where sauda_date like '2025-09%') on 1=1

left join

(select total_net_value_in_cr*-1 as jul_25 from book_cte where sauda_date like '2025-08%') on 1=1

left join

(select total_net_value_in_cr*-1 as aug_25 from book_cte where sauda_date like '2025-09%') on 1=1

left join

(select total_net_value_in_cr*-1 as sep_25 from book_cte where sauda_date like '2025-10%') on 1=1
)

union all

(
select 2 as "sno", 'Net Book' as "parameter", 'Crores' as "unit", 
q4_25, q1_26, jul_25, aug_25, sep_25

from

(select funded_amount_in_cr*-1 as q4_25 from book_cte where sauda_date like '2025-06%')

left join

(select funded_amount_in_cr*-1 as q1_26 from book_cte where sauda_date like '2025-09%') on 1=1

left join

(select funded_amount_in_cr*-1 as jul_25 from book_cte where sauda_date like '2025-08%') on 1=1

left join

(select funded_amount_in_cr*-1 as aug_25 from book_cte where sauda_date like '2025-09%') on 1=1

left join

(select funded_amount_in_cr*-1 as sep_25 from book_cte where sauda_date like '2025-10%') on 1=1
)

union all

(
select 3 as "sno", 'Average Book' as "parameter", 'Lakhs' as "unit", 
q4_25, q1_26, jul_25, aug_25, sep_25

from

(select sum(funded_amount_in_cr*-1)/90*100 as q4_25 from book_cte where sauda_date like '2025-04%' or
                                                                    sauda_date like '2025-05%' or
                                                                    sauda_date like '2025-06%')


left join

(select sum(funded_amount_in_cr*-1)/91*100 as q1_26 from book_cte where sauda_date like '2025-07%' or
                                                                    sauda_date like '2025-08%' or
                                                                    sauda_date like '2025-09%') on 1=1

left join

(select funded_amount_in_cr*-1/31*100 as jul_25 from book_cte where sauda_date like '2025-08%') on 1=1

left join

(select funded_amount_in_cr*-1/31*100 as aug_25 from book_cte where sauda_date like '2025-09%') on 1=1

left join

(select funded_amount_in_cr*-1/(select calendar_days from sep_cte)*100 as sep_25 from book_cte where sauda_date like '2025-10%') on 1=1
)

union all
(
select 4 as "sno", 'Blended Yield' as "parameter", 'Lakhs' as "unit",
sum(case when a.months >= '2025-04' and a.months <= '2025-06' then (brokerage + interest)/100000 end)/
(select sum(funded_amount_in_cr*-1)/90*4 from book_cte where sauda_date like '2025-01%' or
                                                                    sauda_date like '2025-02%' or
                                                                    sauda_date like '2025-03%') as last_2q,

sum(case when a.months >= '2025-07' and a.months <= '2025-09' then (brokerage + interest)/100000 end)/
(select sum(funded_amount_in_cr*-1)/91*4 from book_cte where sauda_date like '2025-04%' or
                                                                    sauda_date like '2025-05%' or
                                                                    sauda_date like '2025-06%') as last_q,

sum(case when a.months = '2025-08' then (brokerage + interest)/100000 end)/
(select funded_amount_in_cr*-1/31*12 from book_cte where sauda_date like '2025-07%') as last_2m,

sum(case when a.months = '2025-09' then (brokerage + interest)/100000 end)/
(select funded_amount_in_cr*-1/31*12 from book_cte where sauda_date like '2025-08%') as last_m,

sum(case when a.months >= '2025-10' then (brokerage + interest)/100000 end)/
(select funded_amount_in_cr*-1/(select calendar_days from sep_cte)*12 from book_cte where sauda_date like '2025-09%') as current_m

from
((select * from analytics_team.orders_cte) a
left join
(select to_char(date(dpc_date), 'yyyy-mm') as months, sum(interest_charges) as interest
 from dbo.staging_accrual_charges_mtf_history
 group by 1) b on a.months = b.months)
)

union all

(select 6 as sno, 'New Users' as parameter, 'Thousands' as unit,
sum(case when months >= '2025-04' and months <= '2025-06' then users end)::float/1000 as last_2q,
sum(case when months >= '2025-07' and months <= '2025-09' then users end)::float/1000 as last_q,
sum(case when months = '2025-08' then users end)::float/1000 as last_2m,
sum(case when months = '2025-09' then users end)::float/1000 as last_m,
sum(case when months = '2025-10' then users end)::float/1000 as current_m
from
(select to_char(mtf_ftd, 'yyyy-mm') as months, count(user_id) as users
 from analytics_team.mv_ever_traded_user_behaviour_v1_main_orders
 group by 1)
)

union all

(select 7 as sno, 'Total Users' as parameter, 'Thousands' as unit,
count(case when months >= '2025-04' and months <= '2025-06' then client_id end)::float/1000 as last_2q,
count(case when months >= '2025-07' and months <= '2025-09' then client_id end)::float/1000 as last_q,
count(case when months = '2025-08' then client_id end)::float/1000 as last_2m,
count(case when months = '2025-09' then client_id end)::float/1000 as last_m,
count(case when months = '2025-10' then client_id end)::float/1000 as current_m
from
(select distinct client_id, to_char(date(good_till_days_date), 'yyyy-mm') as months
from eq_summary.order_summary where date(good_till_days_date) >= '2025-01-04' and product_name = 'MTF' and traded_qty > 0)
)

union all

(select 8 as sno, 'Orders' as parameter, 'Crores' as unit,
sum(case when months >= '2025-04' and months <= '2025-06' then orders end)::float/100000 as last_2q,
sum(case when months >= '2025-07' and months <= '2025-09' then orders end)::float/100000 as last_q,
sum(case when months = '2025-08' then orders end)::float/100000 as last_2m,
sum(case when months = '2025-09' then orders end)::float/100000 as last_m,
sum(case when months = '2025-10' then orders end)::float/100000 as current_m

from analytics_team.orders_cte
)

union all
(select 9 as sno, 'Brokerage' as parameter, 'Lakhs' as unit,
sum(case when months >= '2025-01' and months <= '2025-03' then brokerage end)/100000 as last_2q,
sum(case when months >= '2025-04' and months <= '2025-06' then brokerage end)/100000 as last_q,
sum(case when months = '2025-07' then brokerage end)/100000 as last_2m,
sum(case when months = '2025-08' then brokerage end)/100000 as last_m,
sum(case when months = '2025-09' then brokerage end)/100000 as current_m

from analytics_team.orders_cte
)

union all

(select 10 as sno, 'Interest' as parameter, 'Crores' as unit,
sum(case when months >= '2025-04' and months <= '2025-06' then interest end)/10000000 as last_2q,
sum(case when months >= '2025-07' and months <= '2025-09' then interest end)/10000000 as last_q,
sum(case when months = '2025-08' then interest end)/10000000 as last_2m,
sum(case when months = '2025-09' then interest end)/10000000 as last_m,
sum(case when months = '2025-10' then interest end)/10000000 as current_m

from
(select to_char(date(dpc_date), 'yyyy-mm') as months, sum(interest_charges) as interest
 from dbo.staging_accrual_charges_mtf_history
 group by 1)
)

union all

(select 11 as sno, 'Turnover' as parameter, 'Crores' as unit,
sum(case when months >= '2025-04' and months <= '2025-06' then turnover end)/10000000 as last_2q,
sum(case when months >= '2025-07' and months <= '2025-09' then turnover end)/10000000 as last_q,
sum(case when months = '2025-08' then turnover end)/10000000 as last_2m,
sum(case when months = '2025-09' then turnover end)/10000000 as last_m,
sum(case when months = '2025-10' then turnover end)/10000000 as current_m

from analytics_team.orders_cte
)

union all

(
select 12 as "sno", 'Cost of Funds' as "parameter", 'Crores' as "unit", 
q4_25, q1_26, jul_25, aug_25, sep_25

from

(select sum(funded_amount_in_cr*-1)*0.0925*62/90 as q4_25 from book_cte where sauda_date like '2025-04%' or
                                                                    sauda_date like '2025-05%' or
                                                                    sauda_date like '2025-06%')


left join

(select sum(funded_amount_in_cr*-1)*0.0925*61/91 as q1_26 from book_cte where sauda_date like '2025-07%' or
                                                                    sauda_date like '2025-08%' or
                                                                    sauda_date like '2025-09%') on 1=1

left join

(select funded_amount_in_cr*-1*0.0925*23/31 as jul_25 from book_cte where sauda_date like '2025-08%') on 1=1

left join

(select funded_amount_in_cr*-1*0.0925*19/31 as aug_25 from book_cte where sauda_date like '2025-09%') on 1=1

left join

(select funded_amount_in_cr*-1*0.0925*(select trade_days from sep_cte)/(select calendar_days from sep_cte) as sep_25 from book_cte where sauda_date like '2025-10%') on 1=1
));
