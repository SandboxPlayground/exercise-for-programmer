-- 02-validate-input: Validate all 4 employee fields without short-circuiting.
WITH
ws(chars) AS (
    SELECT ' ' || char(9) || char(10) || char(13)
),
fields AS (
    SELECT
        trim(COALESCE((SELECT v FROM _params WHERE k = 'first_name'), ''), ws.chars) AS first_name,
        trim(COALESCE((SELECT v FROM _params WHERE k = 'last_name'), ''), ws.chars) AS last_name,
        COALESCE((SELECT v FROM _params WHERE k = 'zip_code'), '') AS zip_code,
        COALESCE((SELECT v FROM _params WHERE k = 'employee_id'), '') AS employee_id
    FROM ws
),
errors(ord, msg) AS (
    SELECT 1, CASE
        WHEN first_name = '' THEN 'first_name: must not be empty'
        WHEN length(first_name) < 2 THEN 'first_name: must be at least 2 characters'
    END FROM fields
    UNION ALL
    SELECT 2, CASE
        WHEN last_name = '' THEN 'last_name: must not be empty'
        WHEN length(last_name) < 2 THEN 'last_name: must be at least 2 characters'
    END FROM fields
    UNION ALL
    SELECT 3, CASE
        WHEN NOT (zip_code GLOB '[0-9][0-9][0-9][0-9][0-9]') THEN 'zip_code: must be exactly 5 digits'
    END FROM fields
    UNION ALL
    SELECT 4, CASE
        WHEN NOT (employee_id GLOB '[A-Z][A-Z]-[0-9][0-9][0-9][0-9]') THEN 'employee_id: must match AA-1234'
    END FROM fields
),
active_errors AS (
    SELECT ord, msg FROM errors WHERE msg IS NOT NULL
),
out_rows(ord, line) AS (
    SELECT ord, 'E:' || msg FROM active_errors
    UNION ALL
    SELECT 0, 'O:OK' WHERE NOT EXISTS (SELECT 1 FROM active_errors)
)
SELECT line FROM out_rows ORDER BY ord;
