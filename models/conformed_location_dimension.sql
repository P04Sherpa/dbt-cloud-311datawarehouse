{{ config(materialized='table') }}

WITH mvc_locs AS (
    SELECT DISTINCT
        COALESCE(
            NULLIF(UPPER(TRIM(CAST(borough AS STRING))), ''),
            'UNKNOWN'
        ) AS borough,
        CASE
            WHEN NULLIF(REGEXP_REPLACE(TRIM(CAST(zip_code AS STRING)), r'\.0$', ''), '') IS NULL
              OR UPPER(TRIM(CAST(zip_code AS STRING))) IN ('NO ZIPCODE', 'NA')
                THEN 'UNKNOWN'
            ELSE REGEXP_REPLACE(TRIM(CAST(zip_code AS STRING)), r'\.0$', '')
        END AS zip_code
    FROM {{ ref('location_dimension_motor_vehicle_collisions') }}
    WHERE UPPER(TRIM(CAST(borough AS STRING))) != 'NO BOROUGH'
       OR borough IS NULL
),

mvc_locs_clean AS (
    SELECT DISTINCT
        CASE
            WHEN borough IS NULL
              OR TRIM(CAST(borough AS STRING)) = ''
              OR UPPER(TRIM(CAST(borough AS STRING))) IN ('NO BOROUGH', 'NA')
                THEN 'UNKNOWN'
            ELSE UPPER(TRIM(CAST(borough AS STRING)))
        END AS borough,
        CASE
            WHEN zip_code IS NULL
              OR TRIM(CAST(zip_code AS STRING)) = ''
              OR UPPER(TRIM(CAST(zip_code AS STRING))) IN ('NO ZIPCODE', 'NA')
                THEN 'UNKNOWN'
            ELSE REGEXP_REPLACE(TRIM(CAST(zip_code AS STRING)), r'\.0$', '')
        END AS zip_code
    FROM {{ ref('location_dimension_motor_vehicle_collisions') }}
),

sc_locs_clean AS (
    SELECT DISTINCT
        CASE
            WHEN borough IS NULL
              OR TRIM(CAST(borough AS STRING)) = ''
              OR UPPER(TRIM(CAST(borough AS STRING))) IN ('NO BOROUGH', 'NA')
                THEN 'UNKNOWN'
            ELSE UPPER(TRIM(CAST(borough AS STRING)))
        END AS borough,
        CASE
            WHEN incident_zip IS NULL
              OR TRIM(CAST(incident_zip AS STRING)) = ''
              OR UPPER(TRIM(CAST(incident_zip AS STRING))) IN ('NO ZIPCODE', 'NA')
                THEN 'UNKNOWN'
            ELSE REGEXP_REPLACE(TRIM(CAST(incident_zip AS STRING)), r'\.0$', '')
        END AS zip_code
    FROM {{ ref('location_dimension_street_conditions') }}
),

unioned AS (
    SELECT borough, zip_code FROM mvc_locs_clean
    UNION DISTINCT
    SELECT borough, zip_code FROM sc_locs_clean
)

SELECT
    ROW_NUMBER() OVER (ORDER BY borough, zip_code) AS conformed_location_id,
    borough,
    zip_code,
    CURRENT_TIMESTAMP() AS loaded_at
FROM unioned
ORDER BY borough, zip_code