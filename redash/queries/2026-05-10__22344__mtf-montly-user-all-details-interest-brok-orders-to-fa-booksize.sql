-- Redash query export
-- id: 22344
-- name: mtf montly user all details ( interest , brok , orders , TO , FA , booksize )
-- created_at: 2026-05-10T19:16:11.110Z
-- updated_at: 2026-05-10T19:16:11.110Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH base AS (
    select a.*,fa,orders,turnover,to_char(mtf_ir_ready,'yyyy-mm') as ir_months,to_char(mtf_first_trade_date,'yyyy-mm') as ftd_months,booksize from 
    (select user_id, ucc, date(order_date) as date, sum(mtf_interest) as mtf_interest, sum(mtf_brokerage) as mtf_brokerage
    from analytics_team.user_wise_brokerage_daily_v2 
    where to_char(date(order_date),'yyyy-mm') = to_char(current_date,'yyyy-mm')
    group by 1,2,3
    having sum(mtf_interest)>0 or sum(mtf_brokerage)>0) a
    left join 
    (
            SELECT 
                party_code pc,
                sauda_date sd,
                SUM(ABS(mtfledbal)) AS fa
            FROM (
                SELECT * 
                FROM (
                    SELECT
                        party_code,
                        DATE(sauda_date) AS sauda_date,
                        mtfledbal,
                        sno,
                        ROW_NUMBER() OVER (
                            PARTITION BY party_code, sauda_date
                            ORDER BY sno DESC
                        ) AS rnk
                    FROM dbo.tbl_mtf_data  
                ) a  
                WHERE rnk = 1
            ) a
            GROUP BY 1, 2
            having to_char(sd,'yyyy-mm') = to_char(current_date,'yyyy-mm')
        ) b
        on a.ucc= b.pc and a.date = b.sd
    left join 
    (SELECT client_id as user_id,
           date(good_till_days_date) AS date,
           count(DISTINCT exch_order_no) AS orders,
           sum(avg_traded_price*traded_qty) AS turnover
    FROM eq_summary.order_summary
    WHERE SEGMENT='E'
      AND traded_qty>0
      AND product='F'
      AND to_char(date(good_till_days_date),'yyyy-mm') = to_char(current_date,'yyyy-mm')
    GROUP BY 1,2) c
    on a.user_id=c.user_id and a.date=c.date
    left join
    (select user_id, date(readiness_date) as mtf_ir_ready from mf_paytmmoney.ir_users 
    where sub_product = 'MTF' and financial_product = 'EQUITY'
    ) d
    on a.user_id=d.user_id
    left join 
    (select client_id as user_id, min(good_till_days_date::date) as mtf_first_trade_date 
    from eq_summary.order_summary
    where traded_qty > 0 and segment = 'E' and product = 'F'
    group by client_id) e 
    on a.user_id=e.user_id
    left join 
    (select * from 
    (select party_code,user_id,sauda_date,booksize,
    ROW_NUMBER() OVER (
                            PARTITION BY party_code, CAST(sauda_date AS DATE)
                            ORDER BY party_code
                        ) AS rnk
    from 
    (select * from
                        (SELECT 
                            equity_ucc AS party_code,
                            NPT_client_id::VARCHAR AS user_id,
                            DATE(npt_archived_date) AS sauda_date,
                            SUM(ABS(NPT_NET_val)) AS booksize
                        FROM eq_mo_oms.net_position_table_archive sub
                        LEFT JOIN mf_paytmmoney.user_onboarding_details u 
                            ON sub.NPT_client_id = u.user_id
                        WHERE 
                            NPT_NET_QTY > 0
                            AND NPT_Prod_id = 'F'
                            AND to_char(DATE(npt_archived_date),'yyyy-mm') = to_char(current_date,'yyyy-mm')
                        GROUP BY 1, 2, 3)
                        UNION ALL 
                        SELECT 
                            equity_ucc AS party_code,
                            NPT_client_id::VARCHAR AS user_id,
                            DATE(current_date) AS sauda_date,
                            SUM(ABS(NPT_NET_val)) AS booksize
                        FROM eq_mo_oms.net_position_table sub
                        LEFT JOIN mf_paytmmoney.user_onboarding_details u 
                            ON sub.NPT_client_id = u.user_id
                        WHERE 
                            NPT_NET_QTY > 0
                            AND NPT_Prod_id = 'F'
                        GROUP BY 1, 2, 3
                    )  )
    where rnk=1 
    and to_char(date(sauda_date),'yyyy-mm') = to_char(current_date,'yyyy-mm')
    ) f
    on a.user_id = f.user_id and a.date = f.sauda_date
),
-- pick last available date per user for fa and booksize
latest_per_user AS (
    SELECT
        user_id,
        MAX(date) AS last_date
    FROM base
    GROUP BY 1
)
SELECT
    b.user_id,
    b.ucc,
    b.ir_months,
    b.ftd_months,
    SUM(b.mtf_interest)                                                          AS total_interest,
    SUM(b.mtf_brokerage)                                                         AS total_brokerage,
    SUM(b.orders)                                                                AS total_orders,
    SUM(b.turnover)                                                              AS total_turnover,
    MAX(CASE WHEN b.date = l.last_date THEN b.fa END)                           AS fa,        -- last day value
    MAX(CASE WHEN b.date = l.last_date THEN b.booksize END)                     AS booksize   -- last day value
FROM base b
JOIN latest_per_user l ON b.user_id = l.user_id
GROUP BY 1,2,3,4;
