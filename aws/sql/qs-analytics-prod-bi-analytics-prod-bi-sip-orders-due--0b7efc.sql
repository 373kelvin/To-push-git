-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-sip_orders_due
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-sip_orders_due
-- fetched_at: 2026-06-30 04:54:45
--
truncate table analytics_team.sip_orders_due;
insert into analytics_team.sip_orders_due
(select distinct client_id as user_id,enc_first_name,enc_last_name, Actual_SIP_amount as sip_value, sips from 
(select CLIENT_ID,symbol_name, FREQUENCY, SIP_DAY, SIP_DATE,paytm_scrip_id,amount,a.STATUS,qty,created_at,invest_type,enc_first_name,enc_last_name,
row_number() over(partition by  CLIENT_ID order by created_at desc) as rnk,
date(getdate())+7 as dates,sips,avg_bc_close,

sum((case when invest_type='QUANTITY' then qty*avg_bc_close else amount end)) over(partition by CLIENT_ID) as Actual_SIP_amount,
mandate



from 
(select CLIENT_ID, FREQUENCY, SIP_DAY, SIP_DATE,paytm_scrip_id,amount,a.STATUS,qty,a.created_at,invest_type,enc_first_name,enc_last_name,
row_number() over(partition by  CLIENT_ID order by a.created_at desc) as rnk,
date(getdate())+7 as dates,
count(paytm_scrip_id) over(partition by CLIENT_ID) as sips
from  eq_fo.sip_instruction as a
left join 
mf_kyc.kyc_user_details as b on a.client_id = b.user_id
where (upper(SIP_DAY)=upper(to_char(date(getdate())+7,'day')) or SIP_DATE=to_char(date(getdate())+7,'dd'))
AND a.STATUS='ACTIVE'
order by CLIENT_ID desc
) a

left join

(
            SELECT id, symbol_name,symbol,isin from bodatadb.equity_scrip_master
            UNION ALL
            SELECT DISTINCT id, symbol_name,symbol,isin from bodatadb.etf_scrip_master
            UNION ALL
            SELECT DISTINCT id, symbol_name,symbol,isin from bodatadb.reit_scrip_master
            UNION ALL
            SELECT DISTINCT id, symbol_name,symbol, isin from bodatadb.invit_scrip_master
            UNION ALL
            SELECT DISTINCT id, symbol_name,symbol,isin from bodatadb.bond_scrip_master
    ) b
on a.paytm_scrip_id = b.id

left join

(
    SELECT 
        tckrsymb,
        AVG(clspric) AS avg_bc_close
    FROM analytics_team.bhav_copy_eod
    WHERE src IN ('NSE', 'BSE')
    GROUP BY 1
) c
on b.symbol=c.tckrsymb
left join
(select distinct user_id, 'SUCCESS' as mandate from 
(
SELECT  DISTINCT user_id::varchar,
        status,
        state,
        mandate_id, 
        row_number() over(partition by user_id order by updated_at desc) as rnk
FROM pm_mandates.mandate_entity 
WHERE client_origin = 22 
AND mandate_sub_type = 'UPI'
AND is_delete = 0 
AND bank_id IS NOT NULL
) where rnk=1 and status='SUCCESS'
) d
on a.CLIENT_ID=d.user_id
)
where  Actual_SIP_amount is not null and mandate is null)
