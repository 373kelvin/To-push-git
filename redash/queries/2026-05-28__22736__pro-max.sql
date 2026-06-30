-- Redash query export
-- id: 22736
-- name: PRO MAX
-- created_at: 2026-05-25T11:26:19.668Z
-- updated_at: 2026-05-28T20:19:18.997Z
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
        
       (CASE

  -- 1. Only ETF trades (unchanged — was already correct)
  WHEN (etf_delivery > 0 OR etf_mtf > 0 OR etf_T5 > 0)
       AND non_etf_delivery = 0 AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO = 0
  THEN 'only_etf'

  -- 2. ETF cash delivery + non-ETF cash trades  [FIXED: OR→AND at end, =0→>0 on etf checks]
  WHEN (etf_delivery > 0 OR etf_mtf > 0 OR etf_T5 > 0)
       AND non_etf_delivery > 0
       AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO = 0
  THEN 'Cash_etf_with_cash_trade'

  -- 3. ETF MTF + ETF (no non-ETF delivery/cash)  [FIXED: OR→AND at end, =0→>0 on etf_mtf]
  WHEN etf_mtf > 0
       AND etf_delivery = 0 AND etf_T5 = 0
       AND non_etf_delivery = 0 AND non_etf_mtf > 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO = 0
  THEN 'only_MTF_with_etf'

  -- 4. ETF T5 only  [FIXED: OR→AND at end, =0→>0 on etf_T5]
  WHEN etf_T5 > 0
       AND etf_delivery = 0 AND etf_mtf = 0
       AND non_etf_delivery = 0 AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO = 0
  THEN 'only_T5_with_etf'

  -- 5–18: No ETF at all (these were already correct — reproduced as-is)
  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery > 0 AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO = 0
  THEN 'only_eq'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery = 0 AND non_etf_mtf > 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO = 0
  THEN 'only_mtf'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery = 0 AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra > 0 AND FNO = 0
  THEN 'only_intraday'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery = 0 AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO > 0
  THEN 'only_fno'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery = 0 AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra > 0 AND FNO > 0
  THEN 'fno_&_intraday'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery > 0 AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra > 0 AND FNO = 0
  THEN 'cash_&_intraday'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery > 0 AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO > 0
  THEN 'cash_&_fno'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery > 0 AND non_etf_mtf > 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO = 0
  THEN 'cash_&_mtf'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery = 0 AND non_etf_mtf > 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO > 0
  THEN 'fno_&_mtf'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery > 0 AND non_etf_mtf > 0 AND non_etf_t5 = 0
       AND intra = 0 AND FNO > 0
  THEN 'fno_&_cash_&_mtf'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery > 0 AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra > 0 AND FNO > 0
  THEN 'fno_&_cash_&_intraday'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery > 0 AND non_etf_mtf > 0 AND non_etf_t5 = 0
       AND intra > 0 AND FNO > 0
  THEN 'fno_&_cash_&_intraday_&_mtf'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery > 0 AND non_etf_mtf > 0 AND non_etf_t5 = 0
       AND intra > 0 AND FNO = 0
  THEN 'cash_&_intraday_&_mtf'

  WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_T5 = 0
       AND non_etf_delivery = 0 AND non_etf_mtf > 0 AND non_etf_t5 = 0
       AND intra > 0 AND FNO = 0
  THEN 'intraday_&_mtf'
  
  WHEN etf_delivery = 0 AND non_etf_delivery = 0
     AND etf_mtf = 0    AND non_etf_mtf = 0
     AND etf_T5 = 0     AND non_etf_t5 = 0
     AND intra = 0      AND FNO = 0
THEN 'Zero_Buy'
--
-- ADDED FROM HERE 
--
-- etf_mtf combined with non-etf products
WHEN etf_mtf > 0 AND etf_delivery = 0 AND etf_t5 = 0
     AND (non_etf_delivery > 0 OR non_etf_mtf > 0 OR intra > 0 OR fno > 0)
     AND non_etf_t5 = 0
THEN 'etf_mtf_mixed'

-- etf_mtf + t5 combinations
WHEN etf_mtf > 0 AND (non_etf_t5 > 0 OR etf_t5 > 0)
THEN 'etf_mtf_with_t5_mix'

-- non_etf_t5 only (no ETF)
WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_t5 = 0
     AND non_etf_t5 > 0 AND non_etf_delivery = 0 AND non_etf_mtf = 0
     AND intra = 0 AND fno = 0
THEN 'only_t5'

-- non_etf_t5 with cash/mtf/intraday/fno (no ETF)
WHEN etf_delivery = 0 AND etf_mtf = 0 AND etf_t5 = 0
     AND non_etf_t5 > 0
THEN 'non_etf_t5_mixed'

-- etf_t5 mixed with intraday/fno/cash (no etf_mtf)
WHEN etf_t5 > 0 AND etf_mtf = 0 AND etf_delivery = 0
     AND (non_etf_delivery > 0 OR non_etf_mtf > 0 OR non_etf_t5 > 0 OR intra > 0 OR fno > 0)
THEN 'etf_t5_mixed'

-- Zero buy
-- WHEN intra = 0 AND etf_delivery = 0 AND non_etf_delivery = 0
--      AND etf_mtf = 0 AND non_etf_mtf = 0 AND etf_t5 = 0
--      AND non_etf_t5 = 0 AND fno = 0
-- THEN 'Zero_Buy'


WHEN etf_delivery = 0 and etf_mtf = 0 and etf_T5 = 0
     AND non_etf_delivery = 0
     AND non_etf_mtf > 0
     AND intra > 0
     AND FNO > 0
     AND non_etf_t5 = 0
THEN 'intra_fno_mtf_with_etf'

  ELSE 'others' 

END ) as Product_flag,

 (case WHEN (etf_delivery > 0 OR etf_mtf > 0 OR etf_T5 > 0)
       AND non_etf_delivery = 0 AND non_etf_mtf = 0 AND non_etf_t5 = 0
       AND intra = 0 --AND FNO > 0
  THEN 'only_etf' else 'non_etf' end) as etf_only_flag


              


 

FROM public.pml_product_orders_brokerage_table
where traded_date <= '2026-04-30'
GROUP BY client_id
having Product_flag='others' 
order by client_id 
--limit 1000000

)
--group by 1
