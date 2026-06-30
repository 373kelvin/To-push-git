-- Redash query export
-- id: 22709
-- name: PRO MAX ETF bifuracte
-- created_at: 2026-05-23T10:07:38.145Z
-- updated_at: 2026-05-25T10:06:27.114Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--select Product_flag,count(distinct client_id) as users from 
 (SELECT 
    client_id,

    SUM(CASE 
            WHEN sub_product = 'Intraday' 
                 
            THEN orders 
            ELSE 0 
        END) AS  intra,

    -- SUM(CASE 
    --         WHEN sub_product = 'Intraday' 
    --              AND etf_flag = 0 
    --         THEN orders 
    --         ELSE 0 
    --     END) AS non_etf_INT,

    SUM(CASE 
            WHEN sub_product = 'Delivery' 
                 AND etf_flag = 1 and platform ='Stock_sip' 
            THEN orders 
            ELSE 0 
        END) AS etf_Delivery,

    SUM(CASE 
            WHEN sub_product = 'Delivery' 
                 AND etf_flag = 0 
            THEN orders 
            ELSE 0 
        END) AS non_etf_Delivery,

    SUM(CASE 
            WHEN sub_product = 'MTF' 
                 AND etf_flag = 1 
            THEN orders 
            ELSE 0 
        END) AS etf_MTF,

    SUM(CASE 
            WHEN sub_product = 'MTF' 
                 AND etf_flag = 0 
            THEN orders 
            ELSE 0 
        END) AS non_etf_MTF,

    SUM(CASE 
            WHEN sub_product = 'T5' 
                 AND etf_flag = 1 
            THEN orders 
            ELSE 0 
        END) AS etf_T5,

    SUM(CASE 
            WHEN sub_product = 'T5' 
                 AND etf_flag = 0 
            THEN orders 
            ELSE 0 
        END) AS non_etf_T5,

    SUM(CASE 
            WHEN sub_product = 'FNO' 
            THEN orders 
            ELSE 0 
        END) AS FNO,
        
       ( case  when (etf_delivery >0 or etf_mtf > 0 or etf_T5 >0 )
              and non_etf_delivery = 0 and non_etf_mtf = 0 and non_etf_t5 = 0 and intra = 0 and FNO = 0   then 'only_etf'
              
              when (etf_delivery >0 or etf_mtf = 0 or etf_T5 =0 )
              and non_etf_delivery > 0 and non_etf_mtf = 0 and non_etf_t5 = 0 or intra = 0 or FNO = 0   then 'only_Cash_with_etf'
              
              when (etf_delivery =0 or etf_mtf > 0 or etf_T5 =0 )
              and non_etf_delivery = 0 and non_etf_mtf > 0 and non_etf_t5 = 0 or intra = 0 or FNO = 0   then 'only_MTF_with_etf'
              
              when (etf_delivery =0 or etf_mtf = 0 or etf_T5 >0 )
              and non_etf_delivery = 0 and non_etf_mtf > 0 and non_etf_t5 > 0 or intra = 0 or FNO = 0   then 'only_T5_with_etf'
              
              
              when etf_delivery =0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery>0 and non_etf_mtf = 0 and non_etf_t5 = 0 and intra = 0 and FNO = 0   then 'only_eq'
              
              when etf_delivery =0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery=0 and non_etf_mtf > 0 and non_etf_t5 = 0 and intra = 0 and FNO = 0   then 'only_mtf'
              
              when etf_delivery =0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery=0 and non_etf_mtf = 0 and non_etf_t5 = 0 and intra > 0 and FNO = 0   then 'only_intraday'
              
              when etf_delivery =0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery=0 and non_etf_mtf = 0 and non_etf_t5 = 0 and intra = 0 and FNO > 0   then 'only_fno'
              
              when etf_delivery =0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery=0 and non_etf_mtf = 0 and non_etf_t5 = 0 and intra > 0 and FNO > 0   then 'fno_&_intraday'
              
              when etf_delivery =0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery>0 and non_etf_mtf = 0 and non_etf_t5 = 0 and intra > 0 and FNO = 0   then 'cash_&_intraday'
              
              when etf_delivery =0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery>0 and non_etf_mtf = 0 and non_etf_t5 = 0 and intra = 0 and FNO > 0   then 'cash_&_fno'
              
              when etf_delivery = 0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery>0 and non_etf_mtf > 0 and non_etf_t5 = 0 and intra = 0 and FNO = 0   then 'cash_&_mtf'
              
              when etf_delivery = 0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery=0 and non_etf_mtf > 0 and non_etf_t5 = 0 and intra = 0 and FNO > 0   then 'fno_&_mtf'
              
              when etf_delivery = 0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery>0 and non_etf_mtf > 0 and non_etf_t5 = 0 and intra = 0 and FNO > 0   then 'fno_&_cash_&_mtf'
              
              when etf_delivery = 0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery>0 and non_etf_mtf = 0 and non_etf_t5 = 0 and intra > 0 and FNO > 0   then 'fno_&_cash_&_intraday'
              
              when etf_delivery = 0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery>0 and non_etf_mtf > 0 and non_etf_t5 = 0 and intra > 0 and FNO > 0   then 'fno_&_cash_&_intraday_&_mtf'
              
              when etf_delivery = 0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery>0 and non_etf_mtf > 0 and non_etf_t5 = 0 and intra > 0 and FNO = 0   then 'cash_&_intraday_&_mtf'
              
              when etf_delivery = 0 and etf_mtf = 0 and etf_T5 = 0 
              and non_etf_delivery=0 and non_etf_mtf > 0 and non_etf_t5 = 0 and intra > 0 and FNO = 0   then 'intraday_&_mtf'
              
              
              else 'others'
             
             
              end) as Product_flag
              


 

FROM public.pml_product_orders_brokerage_table
where traded_date <= '2026-04-30'
GROUP BY client_id
having Product_flag='others' --and etf_delivery=0 and etf_mtf=0 and etf_t5=0 and intra=0 and non_etf=0
order by client_id limit 1000000

)
--group by 1
