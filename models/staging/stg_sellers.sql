with source as (

    select * from {{ source('raw', 'sellers') }}

),

standardized as (

    -- lowercase, remove accents, collapse repeated spaces
    select
        seller_id,
        seller_zip_code_prefix,
        seller_state,
        seller_city as city_raw,
        regexp_replace(lower(trim(strip_accents(seller_city))), '\s+', ' ', 'g') as city_step1
    from source

),

cut as (

    -- drop everything after a slash, comma, or " - "  (maua/sao paulo -> maua)
    select
        *,
        trim(regexp_replace(city_step1, '\s*(/|,| - ).*$', '')) as city_step2
    from standardized

),

trimmed as (

    -- drop a trailing state code that matches the seller's state  (sao paulo sp -> sao paulo)
    select
        *,
        case
            when city_step2 like ('% ' || lower(seller_state))
                then left(city_step2, length(city_step2) - 3)
            else city_step2
        end as city_step3
    from cut

),

final as (

    select
        seller_id,
        seller_zip_code_prefix as zip_code_prefix,
        case
            when city_step3 = '' then null
            when city_step3 = lower(seller_state) then null
            when regexp_matches(city_step3, '[0-9@]') then null
            else city_step3
        end as city,
        city_raw,
        seller_state as state
    from trimmed

)

select * from final