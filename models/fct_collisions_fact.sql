{{
  config(
    materialized='table'
  )
}}

with location_dimension as (
    select * from {{ ref('location_dimension_motor_vehicle_collisions') }}
),

vehicle_type_dimension as (
    select * from {{ ref('vehicle_type_dimension_motor_vehicle_collision') }}
),

date_dimension as (
    select * from {{ ref('date_dimension') }}
),

all_collisions as (
    select * from {{ ref('motor_vehicle_collisions') }}
)

select
    cld.location_dimension_id,
    vd.vehicle_type_dimension_id,
    dd.date_dim_id,
    1 as collisions_count
from all_collisions acl
left join location_dimension cld
    on coalesce(cast(acl.zip_code as string), 'NA') = coalesce(cast(cld.zip_code as string), 'NA')
   and coalesce(acl.borough, 'NA') = coalesce(cld.borough, 'NA')
   and coalesce(cast(acl.longitude as string), 'NA') = coalesce(cast(cld.longitude as string), 'NA')
   and coalesce(cast(acl.latitude as string), 'NA') = coalesce(cast(cld.latitude as string), 'NA')
left join vehicle_type_dimension vd
    on coalesce(acl.vehicle_type_code1, 'NA') = coalesce(vd.vehicle_type_code1, 'NA')
   and coalesce(acl.vehicle_type_code2, 'NA') = coalesce(vd.vehicle_type_code2, 'NA')
   and coalesce(acl.vehicle_type_code_3, 'NA') = coalesce(vd.vehicle_type_code_3, 'NA')
   and coalesce(acl.vehicle_type_code_4, 'NA') = coalesce(vd.vehicle_type_code_4, 'NA')
   and coalesce(acl.vehicle_type_code_5, 'NA') = coalesce(vd.vehicle_type_code_5, 'NA')
left join date_dimension dd
    on date(acl.crash_date) = dd.full_date