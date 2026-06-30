-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-segment_wise_bkg
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-segment_wise_bkg
-- fetched_at: 2026-06-30 04:24:37
--
truncate table analytics_team.segment_wise_bkg;
insert into analytics_team.segment_wise_bkg
(with orders_cte as(
select a.*, brokerage,
(case 
when trade_date >= '2025-07-01' and trade_date < '2025-10-01' then 'last_2q'
when trade_date >= '2025-10-01' and trade_date < '2025-01-01' then 'last_q'
end) as period_q,
(case
when trade_date >= '2025-11-01' and trade_date < '2025-12-01' then 'last_2m'
when trade_date >= '2025-12-01' and trade_date < '2026-01-01' then 'last_m'
when trade_date >= '2026-01-01' and trade_date < '2026-02-01' then 'current_m'
end) as period_m

from
(select client_id, date(good_till_days_date) as trade_date, exchange, segment, instrument, exch_order_no, product
from eq_summary.order_summary
where traded_qty > 0 and trade_date >= '2025-04-01') a

left join

(select exchange_order_no, brokerage from dbo.vw_cls_trade where date(trade_time) >= '2025-04-01'
union all
select exchange_order_no, brokerage from dbo.vw_cls_trade_fno where date(trade_time) >= '2025-04-01') b 
on a.exch_order_no = b.exchange_order_no
)

select
(case when segment = 'E' then 'Equity' when segment = 'D' then 'F&O' end) as segment,
exchange,
case when segment = 'E' then
    (case 
    when product in ('I', 'B', 'V') then 'Intraday' else 'Delivery' end)
     when segment = 'D' then
    (case 
    when instrument like 'F%' then 'Futures'
    when instrument like 'O%' then 'Options' end)
    end as trade_type,
sum(case when period_q = 'last_2q' then brokerage end) as last_2q_brokerage,
sum(case when period_q = 'last_q' then brokerage end) as last_q_brokerage,
sum(case when period_m = 'last_2m' then brokerage end) as last_2m_brokerage,
sum(case when period_m = 'last_m' then brokerage end) as last_m_brokerage,
sum(case when trade_date >= '2025-11-01' and trade_date <= (current_date - interval '1 month') then brokerage end) as lmtd_brokerage,
sum(case when period_m = 'current_m' then brokerage end) as current_m_brokerage

from orders_cte 
group by 1,2,3
order by 1,2,3)
