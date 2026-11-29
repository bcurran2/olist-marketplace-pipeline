with source as (

    select * from {{ source('raw', 'geolocation') }}

),

cleaned as (

    -- normalize, then drop rows that are duplicates after normalizing
    select distinct
        geolocation_zip_code_prefix                                                     as zip_code_prefix,
        cast(geolocation_lat as double)                                                 as latitude,
        cast(geolocation_lng as double)                                                 as longitude,
        regexp_replace(lower(trim(strip_accents(geolocation_city))), '\s+', ' ', 'g')   as city,
        geolocation_state                                                               as state
    from source

)

select
    *,
    (latitude between -34 and 5.5 and longitude between -74.5 and -28.5) as is_inside_brazil
from cleaned