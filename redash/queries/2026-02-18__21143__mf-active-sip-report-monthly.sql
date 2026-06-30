-- Redash query export
-- id: 21143
-- name: MF_active_sip_report_monthly
-- created_at: 2026-02-18T13:09:35.575Z
-- updated_at: 2026-02-18T13:10:10.818Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--create or replace view MF_active_sip_report as 


select a.dates, a.sip_frequency,a.payment_sip_type, new_sips, active_sips, sip_transactions, total_deleted_sips, "3cf_deleted_sips", voluntary_deleted_sips from
(with dates_cte AS (
    SELECT dateadd(month, -n, date_trunc('month', getdate())) AS dates
    FROM (
        SELECT row_number() over () - 1 as n
        FROM mf_transaction.mf_user_sip
        LIMIT 6
    )
),

sips AS (
    SELECT 
        a.id AS sip_id, 
        a.sip_frequency,payment_sip_type,
        a.sip_registered_date, 
        COALESCE(b.sip_deleted_date, '2099-12-31'::date) AS sip_deleted_date
    FROM 
        (SELECT DISTINCT id, sip_registered_date::date, coalesce(special_type, sip_frequency) as sip_frequency , payment_sip_type
         FROM mf_transaction.mf_user_sip 
         WHERE status IN ('ACTIVE')) a
    LEFT JOIN 
        (SELECT internal_ref_num, date(created_date) AS sip_deleted_date
         FROM mf_transaction.deleted_user_sip) b 
    ON a.id = b.internal_ref_num
)
SELECT 
     to_char(d.dates,'yyyy-mm') as dates, 
    sip_frequency, payment_sip_type ,
    COUNT(distinct s.sip_id) AS active_sips
FROM dates_cte d
INNER JOIN sips s 
    ON d.dates >= s.sip_registered_date 
    AND d.dates <= s.sip_deleted_date
GROUP BY 1,2,3) a
left join
(select to_char(date(transaction_date),'yyyy-mm')as dates, coalesce(special_type, a.sip_frequency) as sip_frequency, payment_sip_type,count(distinct pm_transaction_id) as sip_transactions
from mf_transaction.mf_transaction a
left join
mf_transaction.mf_user_sip b on b.id = a.mf_sip_entity and b.special_type = 'WEEKLY'
where pm_transaction_status = 'SUCCESS' 
and pm_payment_status = 'PAYMENTDONE' 
and date(trade_date)>=(getdate()::date-90)
group by 1,2,3) b on a.dates = b.dates and a.sip_frequency = b.sip_frequency 
and a.payment_sip_type = b.payment_sip_type 
left join
(select to_char(date(created_date),'yyyy-mm') as dates, coalesce(special_type, sip_frequency) as sip_frequency, payment_sip_type ,
count(distinct internal_ref_num) as total_deleted_sips,
count(distinct case when cxl_reason in 
('Due to 3 Consecutive SIP failures', 'Due to 3 Consecutive failures')
then internal_ref_num end) as "3cf_deleted_sips",
count(distinct case when cxl_reason not in 
('Due to 3 Consecutive SIP failures', 'Due to 3 Consecutive failures')
then internal_ref_num end) as voluntary_deleted_sips
from mf_transaction.deleted_user_sip a
left join mf_transaction.mf_user_sip b on a.internal_ref_num = b.id
where date(created_date)>=(getdate()::date-90)
group by 1,2,3) c on a.dates = c.dates and a.sip_frequency = c.sip_frequency
and a.payment_sip_type = c.payment_sip_type 

left join

(select to_char(sip_registered_date::date,'yyyy-mm') as dates, coalesce(special_type, sip_frequency) as sip_frequency,payment_sip_type, count(distinct id) as new_sips
from mf_transaction.mf_user_sip
where date(sip_registered_date)>=(getdate()::date-90) and status in ('ACTIVE', 'DELETED')
group by 1,2,3) d on a.dates = d.dates and a.sip_frequency = d.sip_frequency
and a.payment_sip_type = d.payment_sip_type
ORDER BY 1, case when a.sip_frequency = 'DAILY' then 1
                 when a.sip_frequency = 'WEEKLY' then 2
                 when a.sip_frequency = 'MONTHLY' then 3
            end;
