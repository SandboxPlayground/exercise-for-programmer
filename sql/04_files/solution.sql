-- 04-files: Read file via SQLite readfile(), ASCII-lowercase, extract
-- alphanumeric byte-run tokens via O(N) BLOB-indexed recursive CTE,
-- and emit count-desc / word-asc lines.
WITH RECURSIVE
target AS (
    SELECT COALESCE((SELECT v FROM _params WHERE k = 'path'), '') AS path
),
loaded AS MATERIALIZED (
    SELECT
        target.path,
        readfile(target.path) AS raw_blob
    FROM target
),
content AS MATERIALIZED (
    SELECT
        path,
        raw_blob IS NULL AS missing,
        COALESCE(raw_blob, X'') AS data,
        CASE WHEN raw_blob IS NULL THEN 0 ELSE length(raw_blob) END AS len
    FROM loaded
),
-- Indexing into BLOB via substr(blob, pos, 1) is O(1) in SQLite, avoiding
-- O(N^2) UTF-8 scanning on large text files.
scan(pos, cur, emitted) AS (
    SELECT 1, '', NULL
    FROM content
    WHERE NOT content.missing AND content.len > 0

    UNION ALL

    SELECT
        scan.pos + 1,
        CASE
            WHEN scan.pos <= content.len AND (
                (substr(content.data, scan.pos, 1) >= X'61' AND substr(content.data, scan.pos, 1) <= X'7a')
                OR (substr(content.data, scan.pos, 1) >= X'30' AND substr(content.data, scan.pos, 1) <= X'39')
            ) THEN scan.cur || CAST(substr(content.data, scan.pos, 1) AS TEXT)
            WHEN scan.pos <= content.len
                 AND substr(content.data, scan.pos, 1) >= X'41'
                 AND substr(content.data, scan.pos, 1) <= X'5a'
            THEN scan.cur || lower(CAST(substr(content.data, scan.pos, 1) AS TEXT))
            ELSE ''
        END,
        CASE
            WHEN scan.pos > content.len THEN
                CASE WHEN scan.cur != '' THEN scan.cur ELSE NULL END
            WHEN (substr(content.data, scan.pos, 1) >= X'61' AND substr(content.data, scan.pos, 1) <= X'7a')
                 OR (substr(content.data, scan.pos, 1) >= X'41' AND substr(content.data, scan.pos, 1) <= X'5a')
                 OR (substr(content.data, scan.pos, 1) >= X'30' AND substr(content.data, scan.pos, 1) <= X'39')
            THEN NULL
            WHEN scan.cur != '' THEN scan.cur
            ELSE NULL
        END
    FROM scan
    JOIN content ON scan.pos <= content.len + 1
),
counts AS (
    SELECT emitted AS word, COUNT(*) AS cnt
    FROM scan
    WHERE emitted IS NOT NULL
    GROUP BY emitted
),
out_rows(sort_group, sort_cnt, sort_word, line) AS (
    SELECT 0, 0, '', 'E:Error: cannot read file: ' || path
    FROM content
    WHERE missing

    UNION ALL

    SELECT 1, cnt, word, 'O:' || word || ': ' || cnt
    FROM counts
)
SELECT line
FROM out_rows
ORDER BY sort_group ASC, sort_cnt DESC, sort_word ASC;
