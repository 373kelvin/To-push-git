# AWS Redshift scheduled queries (local metadata)

Real **SQL** is in **AWS Console** on cluster **analytics-prod-bi → Schedules** tab.

## Open the right page (direct link)

```bash
cd tools
./open_aws_redshift.sh
```

Opens:
`https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/cluster-details?cluster=analytics-prod-bi&tab=schedules`

**Wait** for **Scheduled queries (193+)** — placeholder first, then all rows load. Scroll to the bottom.

## Capture links after load

```bash
./capture_aws_schedules.sh
```

## Metadata sync from Redshift (no AWS keys)

```bash
python3 sync_aws_scheduled.py
```

## Dashboard

```bash
python3 dashboard_server.py   # http://127.0.0.1:8777 → AWS Scheduled tab
```
