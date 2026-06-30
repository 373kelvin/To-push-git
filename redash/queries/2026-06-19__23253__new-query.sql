-- Redash query export
-- id: 23253
-- name: New Query
-- created_at: 2026-06-19T10:18:45.904Z
-- updated_at: 2026-06-19T10:18:45.904Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH ranked_orders AS (
    SELECT
        client_id,
        good_till_days_date::date AS trade_date,
        exch_order_time,
        txn_type,
        traded_qty * avg_traded_price AS turnover,
        ROW_NUMBER() OVER (
            PARTITION BY client_id, good_till_days_date::date
            ORDER BY exch_order_time
        ) AS rn
    FROM eq_summary.order_summary
    WHERE status = 'Traded'
      AND segment = 'E'
      AND product = 'F'
      AND Product not in('I','B','V')
      AND traded_qty > 0
      and trade_date>='2026-05-01' and  trade_date<='2026-05-31'
),

filter_base as  
(SELECT
    client_id,
    trade_date,
    exch_order_time,
    
    txn_type AS current_order_txn_type,
    --turnover,

    lead(txn_type, 0) OVER (
        PARTITION BY client_id, trade_date
        ORDER BY exch_order_time
    ) AS first_order_txn_type,
    
    LEAD(turnover, 0) OVER (
            PARTITION BY client_id, trade_date
            ORDER BY exch_order_time
    ) AS first_turnover,

    lead(txn_type, 1) OVER (
        PARTITION BY client_id, trade_date
        ORDER BY exch_order_time
    ) AS second_order_txn_type,
    
    LEAD(turnover, 1) OVER (
            PARTITION BY client_id, trade_date
            ORDER BY exch_order_time
    ) AS second_turnover,

lead(txn_type, 2) OVER (
        PARTITION BY client_id, trade_date
        ORDER BY exch_order_time
    ) AS third_order_txn_type,
    
    LEAD(turnover, 2) OVER (
            PARTITION BY client_id, trade_date
            ORDER BY exch_order_time
    ) AS third_turnover,
    
lead(txn_type, 3) OVER (
        PARTITION BY client_id, trade_date
        ORDER BY exch_order_time
    ) AS fourth_order_txn_type,

LEAD(turnover, 3) OVER (
            PARTITION BY client_id, trade_date
            ORDER BY exch_order_time
    ) AS fourth_turnover,
    

    
    
lead(txn_type, 4) OVER (
        PARTITION BY client_id, trade_date
        ORDER BY exch_order_time
    ) AS fifth_order_txn_type,    
    
LEAD(turnover, 4) OVER (
            PARTITION BY client_id, trade_date
            ORDER BY exch_order_time
    ) AS fifth_turnover,
    
lead(txn_type, 5) OVER (
        PARTITION BY client_id, trade_date
        ORDER BY exch_order_time
    ) AS sixth_order_txn_type,
    
LEAD(turnover, 5) OVER (
            PARTITION BY client_id, trade_date
            ORDER BY exch_order_time
    ) AS sixth_turnover,
    
    
row_number()  over(partition by client_id,trade_date order by exch_order_time asc) as rnk    

FROM ranked_orders --where client_id='1000091363'
ORDER BY client_id, trade_date, exch_order_time ),

mtf_user_identifiers as 
(select * from filter_base where rnk=1 and first_order_txn_type = 'S' 
and  (second_order_txn_type='B' or third_order_txn_type='B' or fourth_order_txn_type='B' or fifth_order_txn_type='B' or sixth_order_txn_type='B') ),

day_turnover as 
(
SELECT client_id,
exch_order_time::date AS trade_date, 
sum(case when txn_type='B' then traded_qty*avg_traded_price end) as buy_turnover,
sum(case when txn_type='S' then traded_qty*avg_traded_price end) as sell_turnover,
sum(traded_qty * avg_traded_price) AS total_turnover

FROM eq_summary.order_summary

WHERE status = 'Traded'
AND segment = 'E'
AND product = 'F'
AND product NOT IN ('I','B','V') 
AND traded_qty > 0 
--AND client_id = '1000091363'   
group by 1,2)

, prev_trade_map AS (
    SELECT
        client_id,
        trade_date,
        LAG(trade_date) OVER (
            PARTITION BY client_id
            ORDER BY trade_date
        ) AS prev_trade_date
    FROM (
        SELECT DISTINCT client_id, trade_date
        FROM day_turnover
    ) x
)



-- select a.*,buy_turnover, sell_turnover, total_turnover,
-- fa as net_funded_amount,
-- booksize as gross_funded_Amt,
-- (gross_funded_Amt-net_funded_amount) as collataral ,

-- pc.fa as prev_day_net_funded,
-- pd.booksize as prev_day_gross_funded,
-- (pd.booksize-pc.fa) as prev_day_collateral


select 
a.*,
buy_turnover,
sell_turnover,
total_turnover,

c.fa as net_funded_amount,
d.booksize as gross_funded_Amt,
(d.booksize - c.fa) as collataral,

pc.fa as prev_day_net_funded,
pd.booksize as prev_day_gross_funded,
(pd.booksize - pc.fa) as prev_day_collateral



from mtf_user_identifiers a
left join  day_turnover b 
on a.client_id = b.client_id and a.trade_date = b.trade_date

left join prev_trade_map p
on a.client_id = p.client_id
and a.trade_date = p.trade_date

left join
(select pc,sd,fa, user_id from analytics_team.vw_mtf_net_funded_amount  a
join mf_paytmmoney.user_onboarding_details  b on a.pc = b.equity_ucc)  as c
on a.client_id=c.user_id and a.trade_date = c.sd

left join 
(select user_id, sauda_date, booksize from vw_mtf_booksize_or_gross_funded_amount) d
on a.client_id=d.user_id and a.trade_date = d.sauda_date


-- NEW--
left join (
    select pc, sd, fa, user_id
    from analytics_team.vw_mtf_net_funded_amount a
    join mf_paytmmoney.user_onboarding_details b
    on a.pc = b.equity_ucc
) pc
on a.client_id = pc.user_id
and p.prev_trade_date = pc.sd

-- previous day gross funded
left join (
    select user_id, sauda_date, booksize
    from vw_mtf_booksize_or_gross_funded_amount
) pd
on a.client_id = pd.user_id
and p.prev_trade_date = pd.sauda_date
