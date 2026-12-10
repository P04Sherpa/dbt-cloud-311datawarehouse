{{
    config(
        materialized='table'
    )
}}

with location_dimension_motor_vehicle_collisions as (
    select * from {{ ref('location_dimension_motor_vehicle_collisions') }}
),

conformed_location_dimension as (
    select * from {{ ref('conformed_location_dimension') }}
),

vehicle_type_dimension_motor_vehicle_collision as (
    select * from {{ ref('vehicle_type_dimension_motor_vehicle_collision') }}
),

contributing_factor_motor_vehicle_collisions as (
    select * from {{ ref('contributing_factor_motor_vehicle_collisions') }}
),

date_dimension as (
    select * from {{ ref('date_dimension') }}
),

all_collisions as (
    select
        *,
        case
            when borough is null
              or trim(cast(borough as string)) = ''
              or upper(trim(cast(borough as string))) in ('NO BOROUGH', 'NA', 'UNKNOWN')
                then 'UNKNOWN'
            else upper(trim(cast(borough as string)))
        end as norm_borough,
        case
            when zip_code is null
              or trim(cast(zip_code as string)) = ''
              or upper(trim(cast(zip_code as string))) in ('NO ZIPCODE', 'NA', 'UNKNOWN')
                then 'UNKNOWN'
            else regexp_replace(trim(cast(zip_code as string)), r'\.0$', '')
        end as norm_zip
    from {{ ref('motor_vehicle_collisions') }}
)

select
    cld.location_dimension_id,
    cld_shared.conformed_location_id,
    vd.vehicle_type_dimension_id,
    cfd.contributing_factor_dimension_id,
    dd.date_dim_id,
    1 as collisions_count
from all_collisions acl
left join conformed_location_dimension as cld_shared
    on upper(trim(cast(cld_shared.borough as string))) = acl.norm_borough
   and regexp_replace(trim(cast(cld_shared.zip_code as string)), r'\.0$', '') = acl.norm_zip
left join location_dimension_motor_vehicle_collisions cld
    on upper(trim(cast(coalesce(cld.borough, 'NA') as string))) = coalesce(acl.borough, 'NA')
   and regexp_replace(trim(cast(coalesce(cld.zip_code, 'NA') as string)), r'\.0$', '') = regexp_replace(trim(cast(coalesce(acl.zip_code, 'NA') as string)), r'\.0$', '')
   and coalesce(cast(acl.longitude as string), 'NA') = coalesce(cast(cld.longitude as string), 'NA')
   and coalesce(cast(acl.latitude as string), 'NA') = coalesce(cast(cld.latitude as string), 'NA')
left join vehicle_type_dimension_motor_vehicle_collision vd
    on coalesce(acl.vehicle_type_code1, 'NA') = coalesce(vd.vehicle_type_code1, 'NA')
   and coalesce(acl.vehicle_type_code2, 'NA') = coalesce(vd.vehicle_type_code2, 'NA')
   and coalesce(acl.vehicle_type_code_3, 'NA') = coalesce(vd.vehicle_type_code_3, 'NA')
   and coalesce(acl.vehicle_type_code_4, 'NA') = coalesce(vd.vehicle_type_code_4, 'NA')
   and coalesce(acl.vehicle_type_code_5, 'NA') = coalesce(vd.vehicle_type_code_5, 'NA')
left join contributing_factor_motor_vehicle_collisions cfd
    on coalesce(acl.contributing_factor_vehicle_1, 'NA') = coalesce(cfd.contributing_factor_vehicle_1, 'NA')
   and coalesce(acl.contributing_factor_vehicle_2, 'NA') = coalesce(cfd.contributing_factor_vehicle_2, 'NA')
   and coalesce(acl.contributing_factor_vehicle_3, 'NA') = coalesce(cfd.contributing_factor_vehicle_3, 'NA')
   and coalesce(acl.contributing_factor_vehicle_4, 'NA') = coalesce(cfd.contributing_factor_vehicle_4, 'NA')
   and coalesce(acl.contributing_factor_vehicle_5, 'NA') = coalesce(cfd.contributing_factor_vehicle_5, 'NA')
left join date_dimension dd
    on safe_cast(substr(trim(cast(acl.crash_date as string)), 1, 10) as date) = dd.full_date