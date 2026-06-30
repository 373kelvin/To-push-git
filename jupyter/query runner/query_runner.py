#!/usr/bin/env python
# coding: utf-8

# In[1]:


# Imports
import boto3
import numpy as np
import pandas as pd
from datetime import datetime, timezone, timedelta
from dateutil.relativedelta import relativedelta
import concurrent.futures
import time
import json


# In[2]:


def get_data(query, redshift_client, cluster_identifier, database, db_user):
    """
    Execute query using AWS Redshift Data API.
    Returns a DataFrame for SELECT queries; returns None for DDL/DML queries.
    """
    try:
        response = redshift_client.execute_statement(
            ClusterIdentifier=cluster_identifier,
            Database=database,
            DbUser=db_user,
            Sql=query
        )

        query_id = response['Id']

        # Wait for completion
        while True:
            desc = redshift_client.describe_statement(Id=query_id)
            status = desc['Status']

            if status == 'FINISHED':
                break
            elif status == 'FAILED':
                raise Exception(f"Query failed: {desc.get('Error', 'Unknown error')}")
            elif status == 'ABORTED':
                raise Exception("Query was aborted")

            time.sleep(1)

        if desc.get("HasResultSet", False):

            rows = []
            columns = None
            next_token = None

            while True:

                if next_token:
                    result = redshift_client.get_statement_result(
                        Id=query_id,
                        NextToken=next_token
                    )
                else:
                    result = redshift_client.get_statement_result(
                        Id=query_id
                    )

                # Extract column names once
                if columns is None:
                    columns = [col['name'] for col in result['ColumnMetadata']]

                for record in result['Records']:
                    row = []
                    for field in record:
                        if 'stringValue' in field:
                            row.append(field['stringValue'])
                        elif 'longValue' in field:
                            row.append(field['longValue'])
                        elif 'doubleValue' in field:
                            row.append(field['doubleValue'])
                        elif 'booleanValue' in field:
                            row.append(field['booleanValue'])
                        else:
                            row.append(None)
                    rows.append(row)

                next_token = result.get('NextToken')

                if not next_token:
                    break

            return pd.DataFrame(rows, columns=columns)

        return None

    except Exception as e:
        print(f"Error executing query: {str(e)}")
        raise e


# In[3]:


# AWS Redshift Data API Configuration
cluster_identifier = 'analytics-prod-bi'
database = 'analytics_bi'
db_user = 'python_ro_user'

# Initialize Redshift Data API client
redshift_client = boto3.client('redshift-data', region_name='ap-south-1')

print("Redshift Data API client initialized successfully")


# In[8]:


query = """
select a.*,fa as net_funded,orders,turnover,
to_char(mtf_ir_ready,'yyyy-mm') as mtf_ir_months,
to_char(ir_ready,'yyyy-mm') as ir_months,
to_char(mtf_first_trade_date,'yyyy-mm') as mtf_ftd_months,
to_char(first_trade_date,'yyyy-mm') as ftd_months,
realised_mtf_pnl,
--mtf_invested,
--mtf_aum,
--mtf_pnl,
booksize,
mtf_last_trade 
from 
(select user_id, ucc, to_char(date(order_date),'yyyy-mm') as months, sum(mtf_interest) as mtf_interest, sum(mtf_brokerage) as mtf_brokerage
from analytics_team.user_wise_brokerage_daily_v2 
where months>='2024-09'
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
        having sd in(
'2024-09-30',
'2024-10-31',
'2024-11-29',
'2024-12-31',
'2025-01-31',
'2025-02-28',
'2025-03-31',
'2025-04-30',
'2025-05-30',
'2025-06-30',
'2025-07-31',
'2025-08-29',
'2025-09-30',
'2025-10-31',
'2025-11-28',
'2025-12-31',
'2026-01-30',
'2026-02-27',
'2026-03-31',
'2026-04-30',
'2026-05-29',
'2026-06-30',
'2026-07-31',
'2026-08-31',
'2026-09-30',
'2026-10-30',
'2026-11-30',
'2026-12-31')
    ) b
    on a.ucc= b.pc and months=to_char(b.sd,'yyyy-mm')
    
left join 
(SELECT client_id as user_id,
       to_char(date(good_till_days_date),'yyyy-mm') AS months,
       count(DISTINCT exch_order_no) AS orders,
       sum(avg_traded_price*traded_qty) AS turnover
FROM eq_summary.order_summary
WHERE SEGMENT='E'
  AND traded_qty>0
  AND product='F'
GROUP BY 1,2
ORDER BY 1) c
on a.user_id=c.user_id and a.months=c.months

left join
(select user_id,
min(case when sub_product = 'MTF' then date(readiness_date)  end ) as mtf_ir_ready,
min(case when sub_product = 'CASH' then date(readiness_date)  end ) as ir_ready

from mf_paytmmoney.ir_users where  financial_product = 'EQUITY' group by 1
) d
on a.user_id=d.user_id

left join 
(select client_id as user_id, 
min(case when segment = 'E' and product = 'F' then  good_till_days_date::date end) as mtf_first_trade_date,
min( good_till_days_date::date) as first_trade_date 

from eq_summary.order_summary
where    traded_qty > 0 --and segment = 'E' and product = 'F'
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
                ))
                
where rnk=1 and date(sauda_date) in(
'2024-09-30',
'2024-10-31',
'2024-11-29',
'2024-12-31',
'2025-01-31',
'2025-02-28',
'2025-03-31',
'2025-04-30',
'2025-05-30',
'2025-06-30',
'2025-07-31',
'2025-08-29',
'2025-09-30',
'2025-10-31',
'2025-11-28',
'2025-12-31',
'2026-01-30',
'2026-02-27',
'2026-03-31',
'2026-04-30',
'2026-05-29',
'2026-06-30',
'2026-07-31',
'2026-08-31',
'2026-09-30',
'2026-10-30',
'2026-11-30',
'2026-12-31'))  f
on a.user_id = f.user_id and a.months=to_char(f.sauda_date,'yyyy-mm')

left join 
(select gld_cam_eq_bo_code as ucc,
to_char(gld_txn_date,'yyyy-mm') as months,
sum(gld_gain_loss_amt) as realised_mtf_pnl
from dbo.gld_txn_gain_loss_dtls_eq_real_mtf a
--where gld_txn_date >= current_date - interval '30d'
group by 1,2
) pnl
on a.ucc = pnl.ucc and a.months=pnl.months

left join 
(select party_code, sum(mtf_invested) as mtf_invested,sum(mtf_aum) as mtf_aum, sum(mtf_aum)-sum(mtf_invested) as Mtf_pnl from 
(select party_code, scrip_cd, isin, curr_cl_rate,sum(qty) as total_qty, avg(cl_rate) as avg_cl_rate, 
avg_cl_rate*total_qty as mtf_invested, curr_cl_rate*total_qty as mtf_aum  from dbo.tbl_mtf_data
--where  party_code='AZ435694' and date(sauda_date)='2026-05-06'
where   date(sauda_date)=date(getdate())-1
group by 1,2,3,4)
group by 1) aum
on a.ucc=aum.party_code

left join
(select user_id, max(order_date) as mtf_last_trade
from analytics_team.user_wise_orders_daily_v2
where mtf_orders > 0
group by 1) p
on a.user_id = p.user_id

limit 100
"""


# In[5]:


df = get_data(query, redshift_client, cluster_identifier, database, db_user)


# In[ ]:


df.to_csv('MTF.csv', index=False)


# In[ ]:


pwd


# In[2]:


jupyter nbconvert --to script query_runner.ipynb

