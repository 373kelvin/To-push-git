-- Redash query export
-- id: 21026
-- name: PMLPRO Fno realised PNL
-- created_at: 2026-02-10T13:00:36.128Z
-- updated_at: 2026-02-10T13:00:53.383Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- select * from dbo.gld_txn_gain_loss_dtls_fno_real
-- where gld_bbc_bo_ucc_code = 'PMLPRO'

select gld_buy_date , gld_instr_code ,
gld_security_no ,
gld_hldg_qty as holding_qty,
gld_buy_price as buy_price,
gld_mkt_sell_price as sell_price,
gld_gain_loss_amt as gross_pnl,
gld_brok_amt as brokerage ,
gld_stt_amt as stt , 
gld_turn_tax as exchange_fee,
gld_stax_amt as GST,
gld_sebi_tax as sebi_fees,
gld_stamp_duty as stamp_duty,
gld_tot_chrgs as total_charges,
gld_gain_loss_amt - gld_tot_chrgs as net_PNL

from dbo.gld_txn_gain_loss_dtls_fno_real
where gld_bbc_bo_ucc_code = 'PMLPRO'
