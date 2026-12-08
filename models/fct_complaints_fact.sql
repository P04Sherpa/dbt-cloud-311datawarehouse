{{
    config(
        materialized='table'
    )
}}

with agency_dimension_street_conditions as (
    select * from {{ ref('agency_dimension_street_conditions') }}
),

complaint_type_dimension_street_conditions as (
    select * from {{ ref('complaint_type_dimension_street_conditions') }}
),

location_dimension_street_conditions as (
    select * from {{ ref('location_dimension_street_conditions') }}
),

conformed_location_dimension as (
    select * from {{ ref('conformed_location_dimension') }}
),

resolution_dimension_street_conditions as (
    select * from {{ ref('resolution_dimension_street_conditions') }}
),

date_dimension as (
    select * from {{ ref('date_dimension') }}
),

all_complaints as (
    select * from {{ ref('street_conditions') }}
)

select
    ad.agency_dim_id,
    ctd.complaint_dimension_id,
    ld.location_dim_id,
    cld_shared.conformed_location_id,
    rd.resolution_dimension_id,
    dd.date_dim_id,
    1 as complaint_count
from all_complaints ac
left join agency_dimension_street_conditions ad
    on coalesce(ac.agency, 'NA') = coalesce(ad.agency, 'NA')
   and coalesce(ac.agency_name, 'NA') = coalesce(ad.agency_name, 'NA')
left join complaint_type_dimension_street_conditions ctd
    on coalesce(ac.complaint_type, 'NA') = coalesce(ctd.complaint_type, 'NA')
   and coalesce(ac.descriptor, 'NA') = coalesce(ctd.descriptor, 'NA')
left join location_dimension_street_conditions ld
    on coalesce(ac.borough, 'NA') = coalesce(ld.borough, 'NA')
   and coalesce(ac.incident_address, 'NA') = coalesce(ld.incident_address, 'NA')
   and coalesce(cast(ac.incident_zip as string), 'NA') = coalesce(cast(ld.incident_zip as string), 'NA')
   and coalesce(cast(ac.latitude as string), 'NA') = coalesce(cast(ld.latitude as string), 'NA')
   and coalesce(cast(ac.longitude as string), 'NA') = coalesce(cast(ld.longitude as string), 'NA')
left join conformed_location_dimension as cld_shared
    on cld_shared.borough = case
        when ac.borough is null
          or trim(cast(ac.borough as string)) = ''
          or upper(trim(cast(ac.borough as string))) in ('NO BOROUGH', 'NA')
            then 'UNKNOWN'
        else upper(trim(cast(ac.borough as string)))
    end
   and cld_shared.zip_code = case
        when ac.incident_zip is null
          or trim(cast(ac.incident_zip as string)) = ''
          or upper(trim(cast(ac.incident_zip as string))) in ('NO ZIPCODE', 'NA')
            then 'UNKNOWN'
        else regexp_replace(trim(cast(ac.incident_zip as string)), r'\.0$', '')
    end
left join resolution_dimension_street_conditions rd
    on coalesce(ac.agency, 'NA') = coalesce(rd.agency, 'NA')
   and coalesce(ac.resolution_description, 'NA') = coalesce(rd.resolution_description, 'NA')
left join date_dimension dd
    on date(ac.created_date) = dd.full_date