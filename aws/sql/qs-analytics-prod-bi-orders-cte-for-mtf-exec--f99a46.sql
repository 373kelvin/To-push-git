-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-orders_cte_for_mtf_exec
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-orders_cte_for_mtf_exec
-- fetched_at: 2026-06-30 04:22:48
--
drop table analytics_team.orders_cte;
select * into analytics_team.orders_cte from(
select months, count(exch_order_no) as orders, sum(brokerage) as brokerage, sum(traded_qty * avg_traded_price) as turnover from
(select exch_order_no, to_char(date(good_till_days_date), 'yyyy-mm') as months, traded_qty, avg_traded_price
 from eq_summary.order_summary
 where product_name = 'MTF' and traded_qty > 0 and date(good_till_days_date) >= '2025-01-01'
) a
left join
(select exchange_order_no, max(brokerage) as brokerage from dbo.vw_cls_trade group by 1) b on a.exch_order_no = b.exchange_order_no
group by 1
);
