from datetime import datetime, timedelta, timezone
import os
import time
import pandas as pd
import requests
from sodapy import Socrata
from google.cloud import bigquery


def socrata_get_with_retry(client, dataset_id, retries=4, delay_seconds=5, **kwargs):
    for attempt in range(1, retries + 1):
        try:
            return client.get(dataset_id, **kwargs)
        except requests.exceptions.HTTPError as err:
            status = err.response.status_code if err.response is not None else None
            if status in (500, 502, 503, 504) and attempt < retries:
                print(f"Socrata {status} on attempt {attempt}/{retries}; retrying in {delay_seconds}s...")
                time.sleep(delay_seconds * attempt)
            else:
                raise


def load_df_to_bq(client, df, table_ref):
    job_config = bigquery.LoadJobConfig(write_disposition="WRITE_TRUNCATE")
    client.load_table_from_dataframe(df, table_ref, job_config=job_config).result()


def build_struct_expr(col_name, dest_field, stg_field):
    stg_subfields = {f.name: f for f in stg_field.fields} if stg_field and stg_field.fields else {}
    parts = []
    for sub in dest_field.fields:
        sub_name = sub.name
        if sub_name in stg_subfields:
            parts.append(f"`{col_name}`.`{sub_name}` AS `{sub_name}`")
        else:
            parts.append(f"NULL AS `{sub_name}`")
    return "STRUCT(" + ", ".join(parts) + f") AS `{col_name}`"


def build_aligned_staging_select(client, dest_project, dest_dataset, dest_table, stg_project, stg_dataset, stg_table):
    dest_table_obj = client.get_table(f"{dest_project}.{dest_dataset}.{dest_table}")
    stg_table_obj = client.get_table(f"{stg_project}.{stg_dataset}.{stg_table}")
    stg_fields = {field.name: field for field in stg_table_obj.schema}

    select_exprs = []
    for dest_field in dest_table_obj.schema:
        col_name = dest_field.name
        if col_name not in stg_fields:
            select_exprs.append(f"NULL AS `{col_name}`")
        elif dest_field.field_type == "RECORD" and dest_field.mode != "REPEATED":
            select_exprs.append(build_struct_expr(col_name, dest_field, stg_fields[col_name]))
        else:
            select_exprs.append(f"`{col_name}`")

    return ",\n            ".join(select_exprs)


project_id = os.environ.get("GCP_PROJECT_ID", "nyc-311-datawarehouse")
app_token = os.environ.get("SOCRATA_API_TOKEN")

data_url = "data.cityofnewyork.us"
data_set = "erm2-nwe9"
collisions_dataset_id = "h9gi-nx95"

dataset_id = "raw"
table_id = "raw_street_conditions"
collisions_table_id = "raw_motor_vehicle_collisions"

lookback_days = 10
lookback_start = (datetime.now(timezone.utc) - timedelta(days=lookback_days)).strftime("%Y-%m-%dT00:00:00")

socrata_client = Socrata(data_url, app_token)
socrata_client.timeout = 600

bq_client = bigquery.Client(project=project_id)
bq_client.create_dataset(f"{project_id}.{dataset_id}", exists_ok=True)

print("Clients initialized successfully.")

# --- 311 Street Conditions Incremental Extract & Deduplication ---
complaint_type = "Street Condition"
start = 0
chunk_size = 2000
results = []
where_clause = f"complaint_type LIKE '%{complaint_type}%' AND created_date >= '{lookback_start}'"

record_count_dict = socrata_get_with_retry(
    socrata_client,
    data_set,
    where=where_clause,
    select="COUNT(*)"
)
record_count = int(record_count_dict[0]["COUNT"])

print(f"Total 311 incremental records to download: {record_count}")

while start < record_count:
    batch = socrata_get_with_retry(
        socrata_client,
        data_set,
        where=where_clause,
        offset=start,
        limit=chunk_size
    )
    results.extend(batch)
    start += len(batch)
    print(f"Downloaded {start} of {record_count} 311 records")
    if len(batch) == 0:
        break

if len(results) > 0:
    df = pd.DataFrame.from_records(results)
    stg_311_name = "stg_street_conditions_incremental"
    staging_table = f"{project_id}.{dataset_id}.{stg_311_name}"
    destination_table = f"{project_id}.{dataset_id}.{table_id}"

    print(f"Loading incremental 311 data into staging table {staging_table}...")
    load_df_to_bq(bq_client, df, staging_table)

    aligned_311_select = build_aligned_staging_select(
        bq_client, project_id, dataset_id, table_id, project_id, dataset_id, stg_311_name
    )

    dedup_311_query = f"""
    CREATE OR REPLACE TABLE `{destination_table}` AS
    SELECT * EXCEPT(row_num)
    FROM (
        SELECT
            *,
            ROW_NUMBER() OVER (PARTITION BY unique_key ORDER BY created_date DESC) AS row_num
        FROM (
            SELECT * FROM `{destination_table}`
            UNION ALL
            SELECT
                {aligned_311_select}
            FROM `{staging_table}`
        )
    )
    WHERE row_num = 1
    """
    bq_client.query(dedup_311_query).result()
    print("Successfully ingested and deduplicated 311 incremental data into BigQuery!")
else:
    print("No new 311 incremental records found.")

# --- Motor Vehicle Collisions Incremental Extract & Deduplication ---
start = 0
chunk_size = 2000
results = []
where_clause = f"crash_date >= '{lookback_start}'"

record_count_dict = socrata_get_with_retry(
    socrata_client,
    collisions_dataset_id,
    where=where_clause,
    select="COUNT(*)"
)
record_count = int(record_count_dict[0]["COUNT"])

print(f"Total collision incremental records to download: {record_count}")

while start < record_count:
    batch = socrata_get_with_retry(
        socrata_client,
        collisions_dataset_id,
        where=where_clause,
        offset=start,
        limit=chunk_size,
        order="crash_date ASC"
    )
    results.extend(batch)
    start += len(batch)
    print(f"Downloaded {start} of {record_count} collision records")
    if len(batch) == 0:
        break

if len(results) > 0:
    df_collisions = pd.DataFrame(results)
    stg_collisions_name = "stg_motor_vehicle_collisions_incremental"
    staging_collisions_table = f"{project_id}.{dataset_id}.{stg_collisions_name}"
    destination_table_collisions = f"{project_id}.{dataset_id}.{collisions_table_id}"

    print(f"Loading incremental collision data into staging table {staging_collisions_table}...")
    load_df_to_bq(bq_client, df_collisions, staging_collisions_table)

    aligned_collisions_select = build_aligned_staging_select(
        bq_client, project_id, dataset_id, collisions_table_id, project_id, dataset_id, stg_collisions_name
    )

    dedup_collisions_query = f"""
    CREATE OR REPLACE TABLE `{destination_table_collisions}` AS
    SELECT * EXCEPT(row_num)
    FROM (
        SELECT
            *,
            ROW_NUMBER() OVER (PARTITION BY collision_id ORDER BY crash_date DESC) AS row_num
        FROM (
            SELECT * FROM `{destination_table_collisions}`
            UNION ALL
            SELECT
                {aligned_collisions_select}
            FROM `{staging_collisions_table}`
        )
    )
    WHERE row_num = 1
    """
    bq_client.query(dedup_collisions_query).result()
    print("Successfully ingested and deduplicated motor vehicle collisions incremental data into BigQuery!")
else:
    print("No new collision incremental records found.")
