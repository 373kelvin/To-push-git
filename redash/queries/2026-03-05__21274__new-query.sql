-- Redash query export
-- id: 21274
-- name: New Query
-- created_at: 2026-03-02T09:57:52.570Z
-- updated_at: 2026-03-05T06:59:38.866Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 115
--blocker...
truncate table analytics_team.ebu_base_MoM_v2 ;
(insert into analytics_team.ebu_base_MoM_v2
select * from 
(SELECT 
  '2024-06' AS months,
  a.user_id,

  (CASE 
    WHEN last_trade_month = '2024-05' AND first_trade <> '2024-05' AND first_trade <> '2024-04' AND first_trade <> '2024-03' THEN 'repeat' 

    WHEN last_trade_month <> '2024-05' AND first_trade <> '2024-05' AND first_trade <> '2024-04' AND first_trade <> '2024-03'
         AND last_trade_month > '2023-05' THEN 'react'

    WHEN last_trade_month <> '2024-05' AND first_trade <> '2024-05' AND first_trade <> '2024-04' AND first_trade <> '2024-03'
         AND last_trade_month <= '2023-05' THEN 'dormant' 

    WHEN first_trade = '2024-05' THEN 'M1'
    WHEN first_trade = '2024-04' THEN 'M2'
    WHEN first_trade = '2024-03' THEN 'M3'
  END) AS ebu_base_type  

FROM (
  SELECT 
    user_id,
    TO_CHAR(MAX(DATE(order_date)), 'yyyy-mm') AS last_trade_month 
  FROM analytics_team.user_wise_orders_daily
  WHERE total_orders > 0 AND DATE(order_date) <= '2024-05-31'
  GROUP BY 1
) a
LEFT JOIN (
  SELECT 
    DISTINCT user_id, 
    TO_CHAR(DATE(first_trade_date), 'yyyy-mm') AS first_trade 
  FROM analytics_team.user_wise_onboarding 
  WHERE DATE(first_trade_date) IS NOT NULL
) b ON a.user_id = b.user_id)



union all

(SELECT 
  '2024-07' AS months,
  a.user_id,

  (CASE 
    WHEN last_trade_month = '2024-06' AND first_trade <> '2024-06' AND first_trade <> '2024-05' AND first_trade <> '2024-04' THEN 'repeat' 

    WHEN last_trade_month <> '2024-06' AND first_trade <> '2024-06' AND first_trade <> '2024-05' AND first_trade <> '2024-04'
         AND last_trade_month > '2023-06' THEN 'react'

    WHEN last_trade_month <> '2024-06' AND first_trade <> '2024-06' AND first_trade <> '2024-05' AND first_trade <> '2024-04'
         AND last_trade_month <= '2023-06' THEN 'dormant' 

    WHEN first_trade = '2024-06' THEN 'M1'
    WHEN first_trade = '2024-05' THEN 'M2'
    WHEN first_trade = '2024-04' THEN 'M3'
  END) AS ebu_base_type  

FROM (
  SELECT 
    user_id,
    TO_CHAR(MAX(DATE(order_date)), 'yyyy-mm') AS last_trade_month 
  FROM analytics_team.user_wise_orders_daily
  WHERE total_orders > 0 AND DATE(order_date) <= '2024-06-30'
  GROUP BY 1
) a
LEFT JOIN (
  SELECT 
    DISTINCT user_id, 
    TO_CHAR(DATE(first_trade_date), 'yyyy-mm') AS first_trade 
  FROM analytics_team.user_wise_onboarding 
  WHERE DATE(first_trade_date) IS NOT NULL
) b ON a.user_id = b.user_id)


union all

(SELECT 
  '2024-08' AS months,
  a.user_id,

  (CASE 
    WHEN last_trade_month = '2024-07' AND first_trade <> '2024-07' AND first_trade <> '2024-06' AND first_trade <> '2024-05' THEN 'repeat' 

    WHEN last_trade_month <> '2024-07' AND first_trade <> '2024-07' AND first_trade <> '2024-06' AND first_trade <> '2024-05'
         AND last_trade_month > '2023-07' THEN 'react'

    WHEN last_trade_month <> '2024-07' AND first_trade <> '2024-07' AND first_trade <> '2024-06' AND first_trade <> '2024-05'
         AND last_trade_month <= '2023-07' THEN 'dormant' 

    WHEN first_trade = '2024-07' THEN 'M1'
    WHEN first_trade = '2024-06' THEN 'M2'
    WHEN first_trade = '2024-05' THEN 'M3'
  END) AS ebu_base_type  

FROM (
  SELECT 
    user_id,
    TO_CHAR(MAX(DATE(order_date)), 'yyyy-mm') AS last_trade_month 
  FROM analytics_team.user_wise_orders_daily
  WHERE total_orders > 0 AND DATE(order_date) <= '2024-07-31'
  GROUP BY 1
) a
LEFT JOIN (
  SELECT 
    DISTINCT user_id, 
    TO_CHAR(DATE(first_trade_date), 'yyyy-mm') AS first_trade 
  FROM analytics_team.user_wise_onboarding 
  WHERE DATE(first_trade_date) IS NOT NULL
) b ON a.user_id = b.user_id)


union all

(SELECT 
  '2024-09' AS months,
  a.user_id,

  (CASE 
    WHEN last_trade_month = '2024-08' AND first_trade <> '2024-08' AND first_trade <> '2024-07' AND first_trade <> '2024-06' THEN 'repeat' 

    WHEN last_trade_month <> '2024-08' AND first_trade <> '2024-08' AND first_trade <> '2024-07' AND first_trade <> '2024-06'
         AND last_trade_month > '2023-08' THEN 'react'

    WHEN last_trade_month <> '2024-08' AND first_trade <> '2024-08' AND first_trade <> '2024-07' AND first_trade <> '2024-06'
         AND last_trade_month <= '2023-08' THEN 'dormant' 

    WHEN first_trade = '2024-08' THEN 'M1'
    WHEN first_trade = '2024-07' THEN 'M2'
    WHEN first_trade = '2024-06' THEN 'M3'
  END) AS ebu_base_type  

FROM (
  SELECT 
    user_id,
    TO_CHAR(MAX(DATE(order_date)), 'yyyy-mm') AS last_trade_month 
  FROM analytics_team.user_wise_orders_daily
  WHERE total_orders > 0 AND DATE(order_date) <= '2024-08-31'
  GROUP BY 1
) a
LEFT JOIN (
  SELECT 
    DISTINCT user_id, 
    TO_CHAR(DATE(first_trade_date), 'yyyy-mm') AS first_trade 
  FROM analytics_team.user_wise_onboarding 
  WHERE DATE(first_trade_date) IS NOT NULL
) b ON a.user_id = b.user_id)


union all

(SELECT 
  '2024-10' AS months,
  a.user_id,

  (CASE 
    WHEN last_trade_month = '2024-09' AND first_trade <> '2024-09' AND first_trade <> '2024-08' AND first_trade <> '2024-07' THEN 'repeat' 

    WHEN last_trade_month <> '2024-09' AND first_trade <> '2024-09' AND first_trade <> '2024-08' AND first_trade <> '2024-07'
         AND last_trade_month > '2023-09' THEN 'react'

    WHEN last_trade_month <> '2024-09' AND first_trade <> '2024-09' AND first_trade <> '2024-08' AND first_trade <> '2024-07'
         AND last_trade_month <= '2023-09' THEN 'dormant' 

    WHEN first_trade = '2024-09' THEN 'M1'
    WHEN first_trade = '2024-08' THEN 'M2'
    WHEN first_trade = '2024-07' THEN 'M3'
  END) AS ebu_base_type  

FROM (
  SELECT 
    user_id,
    TO_CHAR(MAX(DATE(order_date)), 'yyyy-mm') AS last_trade_month 
  FROM analytics_team.user_wise_orders_daily
  WHERE total_orders > 0 AND DATE(order_date) <= '2024-09-30'
  GROUP BY 1
) a
LEFT JOIN (
  SELECT 
    DISTINCT user_id, 
    TO_CHAR(DATE(first_trade_date), 'yyyy-mm') AS first_trade 
  FROM analytics_team.user_wise_onboarding 
  WHERE DATE(first_trade_date) IS NOT NULL
) b ON a.user_id = b.user_id)



union all


(SELECT 
  '2024-11' AS months,
  a.user_id,

  (CASE 
    WHEN last_trade_month = '2024-10' AND first_trade <> '2024-10' AND first_trade <> '2024-09' AND first_trade <> '2024-08' THEN 'repeat' 

    WHEN last_trade_month <> '2024-10' AND first_trade <> '2024-10' AND first_trade <> '2024-09' AND first_trade <> '2024-08'
         AND last_trade_month > '2023-10' THEN 'react'

    WHEN last_trade_month <> '2024-10' AND first_trade <> '2024-10' AND first_trade <> '2024-09' AND first_trade <> '2024-08'
         AND last_trade_month <= '2023-10' THEN 'dormant' 

    WHEN first_trade = '2024-10' THEN 'M1'
    WHEN first_trade = '2024-09' THEN 'M2'
    WHEN first_trade = '2024-08' THEN 'M3'
  END) AS ebu_base_type  

FROM (
  SELECT 
    user_id,
    TO_CHAR(MAX(DATE(order_date)), 'yyyy-mm') AS last_trade_month 
  FROM analytics_team.user_wise_orders_daily
  WHERE total_orders > 0 AND DATE(order_date) <= '2024-10-31'
  GROUP BY 1
) a
LEFT JOIN (
  SELECT 
    DISTINCT user_id, 
    TO_CHAR(DATE(first_trade_date), 'yyyy-mm') AS first_trade 
  FROM analytics_team.user_wise_onboarding 
  WHERE DATE(first_trade_date) IS NOT NULL
) b ON a.user_id = b.user_id)
 

union all

(SELECT 
  '2024-12' AS months,
  a.user_id,

  (CASE 
    WHEN last_trade_month = '2024-11' AND first_trade <> '2024-11' AND first_trade <> '2024-10' AND first_trade <> '2024-09' THEN 'repeat' 

    WHEN last_trade_month <> '2024-11' AND first_trade <> '2024-11' AND first_trade <> '2024-10' AND first_trade <> '2024-09'
         AND last_trade_month > '2023-11' THEN 'react'

    WHEN last_trade_month <> '2024-11' AND first_trade <> '2024-11' AND first_trade <> '2024-10' AND first_trade <> '2024-09'
         AND last_trade_month <= '2023-11' THEN 'dormant' 

    WHEN first_trade = '2024-11' THEN 'M1'
    WHEN first_trade = '2024-10' THEN 'M2'
    WHEN first_trade = '2024-09' THEN 'M3'
  END) AS ebu_base_type  

FROM (
  SELECT 
    user_id,
    TO_CHAR(MAX(DATE(order_date)), 'yyyy-mm') AS last_trade_month 
  FROM analytics_team.user_wise_orders_daily
  WHERE total_orders > 0 AND DATE(order_date) <= '2024-11-30'
  GROUP BY 1
) a
LEFT JOIN (
  SELECT 
    DISTINCT user_id, 
    TO_CHAR(DATE(first_trade_date), 'yyyy-mm') AS first_trade 
  FROM analytics_team.user_wise_onboarding 
  WHERE DATE(first_trade_date) IS NOT NULL
) b ON a.user_id = b.user_id)


union all

(SELECT 
  '2025-01' AS months,
  a.user_id,

  (CASE 
    WHEN last_trade_month = '2024-12' AND first_trade <> '2024-12' AND first_trade <> '2024-11' AND first_trade <> '2024-10' THEN 'repeat' 

    WHEN last_trade_month <> '2024-12' AND first_trade <> '2024-12' AND first_trade <> '2024-11' AND first_trade <> '2024-10'
         AND last_trade_month > '2023-12' THEN 'react'

    WHEN last_trade_month <> '2024-12' AND first_trade <> '2024-12' AND first_trade <> '2024-11' AND first_trade <> '2024-10'
         AND last_trade_month <= '2023-12' THEN 'dormant' 

    WHEN first_trade = '2024-12' THEN 'M1'
    WHEN first_trade = '2024-11' THEN 'M2'
    WHEN first_trade = '2024-10' THEN 'M3'
  END) AS ebu_base_type  

FROM (
  SELECT 
    user_id,
    TO_CHAR(MAX(DATE(order_date)), 'yyyy-mm') AS last_trade_month 
  FROM analytics_team.user_wise_orders_daily
  WHERE total_orders > 0 AND DATE(order_date) <= '2024-12-31'
  GROUP BY 1
) a
LEFT JOIN (
  SELECT 
    DISTINCT user_id, 
    TO_CHAR(DATE(first_trade_date), 'yyyy-mm') AS first_trade 
  FROM analytics_team.user_wise_onboarding 
  WHERE DATE(first_trade_date) IS NOT NULL
) b ON a.user_id = b.user_id)


union all


(SELECT 
  '2025-02' AS months,
  a.user_id,

  (CASE 
    WHEN last_trade_month = '2025-01' AND first_trade <> '2025-01' AND first_trade <> '2024-12' AND first_trade <> '2024-11' THEN 'repeat' 

    WHEN last_trade_month <> '2025-01' AND first_trade <> '2025-01' AND first_trade <> '2024-12' AND first_trade <> '2024-11'
         AND last_trade_month > '2024-01' THEN 'react'

    WHEN last_trade_month <> '2025-01' AND first_trade <> '2025-01' AND first_trade <> '2024-12' AND first_trade <> '2024-11'
         AND last_trade_month <= '2024-01' THEN 'dormant' 

    WHEN first_trade = '2025-01' THEN 'M1'
    WHEN first_trade = '2024-12' THEN 'M2'
    WHEN first_trade = '2024-11' THEN 'M3'
  END) AS ebu_base_type  

FROM (
  SELECT 
    user_id,
    TO_CHAR(MAX(DATE(order_date)), 'yyyy-mm') AS last_trade_month 
  FROM analytics_team.user_wise_orders_daily
  WHERE total_orders > 0 AND DATE(order_date) <= '2025-01-31'
  GROUP BY 1
) a
LEFT JOIN (
  SELECT 
    DISTINCT user_id, 
    TO_CHAR(DATE(first_trade_date), 'yyyy-mm') AS first_trade 
  FROM analytics_team.user_wise_onboarding 
  WHERE DATE(first_trade_date) IS NOT NULL
) b ON a.user_id = b.user_id)



union all

(SELECT 
  '2025-03' AS months,
  a.user_id,

  (CASE 
    WHEN last_trade_month = '2025-02' AND first_trade <> '2025-02' AND first_trade <> '2025-01' AND first_trade <> '2024-12' THEN 'repeat' 

    WHEN last_trade_month <> '2025-02' AND first_trade <> '2025-02' AND first_trade <> '2025-01' AND first_trade <> '2024-12'
         AND last_trade_month > '2024-02' THEN 'react'

    WHEN last_trade_month <> '2025-02' AND first_trade <> '2025-02' AND first_trade <> '2025-01' AND first_trade <> '2024-12'
         AND last_trade_month <= '2024-02' THEN 'dormant' 

    WHEN first_trade = '2025-02' THEN 'M1'
    WHEN first_trade = '2025-01' THEN 'M2'
    WHEN first_trade = '2024-12' THEN 'M3'
  END) AS ebu_base_type  

FROM (
  SELECT 
    user_id,
    TO_CHAR(MAX(DATE(order_date)), 'yyyy-mm') AS last_trade_month 
  FROM analytics_team.user_wise_orders_daily
  WHERE total_orders > 0 AND DATE(order_date) <= '2025-02-28'
  GROUP BY 1
) a
LEFT JOIN (
  SELECT 
    DISTINCT user_id, 
    TO_CHAR(DATE(first_trade_date), 'yyyy-mm') AS first_trade 
  FROM analytics_team.user_wise_onboarding 
  WHERE DATE(first_trade_date) IS NOT NULL
) b ON a.user_id = b.user_id)

union all



(select 
'2025-04' as months,
a.user_id,

( case 
when last_trade_month='2025-03' and first_trade<>'2025-03' and first_trade<>'2025-02' and first_trade<>'2025-01' then 'repeat' 

when last_trade_month<>'2025-03' and first_trade<>'2025-03' and first_trade<>'2025-02' and first_trade<>'2025-01'

and  last_trade_month>'2024-03' then 'react'

when last_trade_month<>'2025-03' and first_trade<>'2025-03' and first_trade<>'2025-02' and  first_trade<>'2025-01'

and last_trade_month<='2024-03' then 'dormant' 

when first_trade='2025-03' then 'M1'

when first_trade='2025-02'  then 'M2'

when first_trade='2025-01'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2025-03-31'
group by 1) a
left join
(select distinct user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)



union all


(select 
'2025-05' as months,
a.user_id,

( case 
when last_trade_month='2025-04' and first_trade<>'2025-04' and first_trade<>'2025-03' and first_trade<>'2025-02' then 'repeat' 

when last_trade_month<>'2025-04' and first_trade<>'2025-04' and first_trade<>'2025-03' and first_trade<>'2025-02'

and  last_trade_month>'2024-04' then 'react'

when last_trade_month<>'2025-04' and first_trade<>'2025-04' and first_trade<>'2025-03' and  first_trade<>'2025-02'

and last_trade_month<='2024-04' then 'dormant' 

when first_trade='2025-04' then 'M1'

when first_trade='2025-03'  then 'M2'

when first_trade='2025-02'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2025-04-30'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)


union all

(select 
'2025-06' as months,
a.user_id,

( case 
when last_trade_month='2025-05' and first_trade<>'2025-05' and first_trade<>'2025-04' and first_trade<>'2025-03' then 'repeat' 

when last_trade_month<>'2025-05' and first_trade<>'2025-05' and first_trade<>'2025-04' and first_trade<>'2025-03'

and  last_trade_month>'2024-05' then 'react'

when last_trade_month<>'2025-05' and first_trade<>'2025-05' and first_trade<>'2025-04' and  first_trade<>'2025-03'

and last_trade_month<='2024-05' then 'dormant' 

when first_trade='2025-05' then 'M1'

when first_trade='2025-04'  then 'M2'

when first_trade='2025-03'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2025-05-31'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)


union all
(select 
'2025-07' as months,
a.user_id,

( case 
when last_trade_month='2025-06' and first_trade<>'2025-06' and first_trade<>'2025-05' and first_trade<>'2025-04' then 'repeat' 

when last_trade_month<>'2025-06' and first_trade<>'2025-06' and first_trade<>'2025-05' and first_trade<>'2025-04'

and  last_trade_month>'2024-06' then 'react'

when last_trade_month<>'2025-06' and first_trade<>'2025-06' and first_trade<>'2025-05' and  first_trade<>'2025-04'

and last_trade_month<='2024-06' then 'dormant' 

when first_trade='2025-06' then 'M1'

when first_trade='2025-05'  then 'M2'

when first_trade='2025-04'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2025-06-30'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)

union all
(select 
'2025-08' as months,
a.user_id,

( case 
when last_trade_month='2025-07' and first_trade<>'2025-07' and first_trade<>'2025-06' and first_trade<>'2025-05' then 'repeat' 

when last_trade_month<>'2025-07' and first_trade<>'2025-07' and first_trade<>'2025-06' and first_trade<>'2025-05'

and  last_trade_month>'2024-07' then 'react'

when last_trade_month<>'2025-07' and first_trade<>'2025-07' and first_trade<>'2025-07' and  first_trade<>'2025-05'

and last_trade_month<='2024-07' then 'dormant' 

when first_trade='2025-07' then 'M1'

when first_trade='2025-06'  then 'M2'

when first_trade='2025-05'  then 'M3'

end) as ebu_base_type  

from

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2025-07-31'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)

union all
(select 
'2025-09' as months,
a.user_id,

( case 
when last_trade_month='2025-08' and first_trade<>'2025-08' and first_trade<>'2025-07' and first_trade<>'2025-06' then 'repeat' 

when last_trade_month<>'2025-08' and first_trade<>'2025-08' and first_trade<>'2025-07' and first_trade<>'2025-06'

and  last_trade_month>'2024-08' then 'react'

when last_trade_month<>'2025-08' and first_trade<>'2025-08' and first_trade<>'2025-08' and  first_trade<>'2025-06'

and last_trade_month<='2024-08' then 'dormant' 

when first_trade='2025-08' then 'M1'

when first_trade='2025-07'  then 'M2'

when first_trade='2025-06'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2025-08-31'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)

union all
(select 
'2025-10' as months,
a.user_id,

( case 
when last_trade_month='2025-09' and first_trade<>'2025-09' and first_trade<>'2025-08' and first_trade<>'2025-07' then 'repeat' 

when last_trade_month<>'2025-09' and first_trade<>'2025-09' and first_trade<>'2025-08' and first_trade<>'2025-07'

and  last_trade_month>'2024-09' then 'react'

when last_trade_month<>'2025-09' and first_trade<>'2025-09' and first_trade<>'2025-09' and  first_trade<>'2025-07'

and last_trade_month<='2024-09' then 'dormant' 

when first_trade='2025-09' then 'M1'

when first_trade='2025-08'  then 'M2'

when first_trade='2025-07'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2025-09-30'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)

union all
(select 
'2025-11' as months,
a.user_id,

( case 
when last_trade_month='2025-10' and first_trade<>'2025-10' and first_trade<>'2025-09' and first_trade<>'2025-08' then 'repeat' 

when last_trade_month<>'2025-10' and first_trade<>'2025-10' and first_trade<>'2025-09' and first_trade<>'2025-08'

and  last_trade_month>'2024-10' then 'react'

when last_trade_month<>'2025-10' and first_trade<>'2025-10' and first_trade<>'2025-10' and  first_trade<>'2025-08'

and last_trade_month<='2024-10' then 'dormant' 

when first_trade='2025-10' then 'M1'

when first_trade='2025-09'  then 'M2'

when first_trade='2025-08'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2025-10-31'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)

union all

(select 
'2025-12' as months,
a.user_id,

( case 
when last_trade_month='2025-11' and first_trade<>'2025-11' and first_trade<>'2025-10' and first_trade<>'2025-09' then 'repeat' 

when last_trade_month<>'2025-11' and first_trade<>'2025-11' and first_trade<>'2025-10' and first_trade<>'2025-09'

and  last_trade_month>'2024-11' then 'react'

when last_trade_month<>'2025-11' and first_trade<>'2025-11' and first_trade<>'2025-11' and  first_trade<>'2025-09'

and last_trade_month<='2024-11' then 'dormant' 

when first_trade='2025-11' then 'M1'

when first_trade='2025-10'  then 'M2'

when first_trade='2025-09'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2025-11-30'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)

union all

(select 
'2026-01' as months,
a.user_id,

( case 
when last_trade_month='2025-12' and first_trade<>'2025-12' and first_trade<>'2025-11' and first_trade<>'2025-10' then 'repeat' 

when last_trade_month<>'2025-12' and first_trade<>'2025-12' and first_trade<>'2025-11' and first_trade<>'2025-10'

and  last_trade_month>'2024-12' then 'react'

when last_trade_month<>'2025-12' and first_trade<>'2025-12' and first_trade<>'2025-12' and  first_trade<>'2025-10'

and last_trade_month<='2024-12' then 'dormant' 

when first_trade='2025-12' then 'M1'

when first_trade='2025-11'  then 'M2'

when first_trade='2025-10'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2025-12-31'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)

union all

(select 
'2026-02' as months,
a.user_id,

( case 
when last_trade_month='2026-01' and first_trade<>'2026-01' and first_trade<>'2025-12' and first_trade<>'2025-11' then 'repeat' 

when last_trade_month<>'2026-01' and first_trade<>'2026-01' and first_trade<>'2025-12' and first_trade<>'2025-11'

and  last_trade_month>'2025-01' then 'react'

when last_trade_month<>'2026-01' and first_trade<>'2026-01' and first_trade<>'2026-01' and  first_trade<>'2025-11'

and last_trade_month<='2025-01' then 'dormant' 

when first_trade='2026-01' then 'M1'

when first_trade='2025-12'  then 'M2'

when first_trade='2025-11'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2026-01-31'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)

union all 


(select 
'2026-03' as months,
a.user_id,

( case 
when last_trade_month='2026-02' and first_trade<>'2026-02' and first_trade<>'2026-01' and first_trade<>'2026-01' then 'repeat' 

when last_trade_month<>'2026-02' and first_trade<>'2026-02' and first_trade<>'2026-01' and first_trade<>'2026-01'

and  last_trade_month>'2025-02' then 'react'

when last_trade_month<>'2026-02' and first_trade<>'2026-02' and first_trade<>'2026-01' and  first_trade<>'2026-01'

and last_trade_month<='2025-02' then 'dormant' 

when first_trade='2026-02' then 'M1'

when first_trade='2026-01'  then 'M2'

when first_trade='2025-12'  then 'M3'

end) as ebu_base_type  


from 

(select user_id,to_char(max(date(order_date)),'yyyy-mm') as  last_trade_month from analytics_team.user_wise_orders_daily
where total_orders>0 and date(order_date)<='2026-02-28'
group by 1) a
left join
(select user_id, to_char(date(first_trade_date),'yyyy-mm') as  first_trade from analytics_team.user_wise_onboarding 
where date(first_trade_date) is not null) b
on a.user_id=b.user_id)
);

-- Add M0
insert into ebu_base_MoM_v2
(select to_char(date(first_trade_date),'yyyy-mm') as months,  user_id, 'M0' as ebu_base_type from analytics_team.user_wise_onboarding
where first_trade_date is not null);

-- Remove null ebu base
delete from analytics_team.ebu_base_mom_v2 where ebu_base_type is null;

select months, ebu_base_type, count(user_id) from analytics_team.ebu_base_mom_v2 where months = '2026-02' group by 1, 2 order by 1 desc, 2 asc
