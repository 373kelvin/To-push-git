-- Redash query export
-- id: 21025
-- name: grossnet pnl quiries
-- created_at: 2026-02-10T12:41:59.338Z
-- updated_at: 2026-02-10T12:42:14.539Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select trade_date, instrument , symbol ,
isNull(sum (case when txn_type = 'B' then traded_qty end ),0) as Buy_qty,
isNull(sum (case when txn_type = 'B' then turnover end ),0) as Buy_value,
isNull(sum (case when txn_type = 'S' then traded_qty end ),0) as Sell_qty,
isNull(sum (case when txn_type = 'S' then turnover end ),0) as Sell_value,
sum(real_PNL) as gross_real_PNL ,

sum(brokerage ) as brokerage,
sum(stt ) as stt , 
sum(exchange_txn_charges) as exchange_txn_charges ,
sum (GST) as GST,
sum(sebi_fees) as sebi_fees ,
sum(stamp_duty) as stamp_duty,
sum(total_charges) as total_charges,
sum(real_PNL) - sum(Total_charges) as net_real_pnl

from 



(
select good_till_days_date::date as trade_date ,
exch_order_no ,txn_type , a.instrument , traded_qty,
traded_qty * avg_traded_price as turnover , 
a.symbol ,
sum(brokerage ) as brokerage, sum(stt ) as stt , sum(exchange_txn_charges) as exchange_txn_charges ,
sum(sgst + igst + cgst) as GST , 
sum(sebi_fees) as sebi_fees ,
sum(stamp_duty) as stamp_duty, 
sum(brokerage + exchange_txn_charges + sebi_fees + stt + igst + sgst + cgst + stamp_duty) as Total_charges,
sum(gld_gain_loss_amt) as real_PNL
from eq_summary.order_summary a
left join dbo.vw_cls_trade_fno b
on a.exch_order_no = b.exchange_order_no 
and ucc = 'PMLPRO'
left join dbo.gld_txn_gain_loss_dtls_fno_real c
on a.exch_order_no = c.gld_exchange_order_no
where traded_qty > 0 
and segment = 'D'
and client_id = 90165
group by 1,2,3,4,5,6,7

   )
   group by 1,2,3
   order by 1,2,3
