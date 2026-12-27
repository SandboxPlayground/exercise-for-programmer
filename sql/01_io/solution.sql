-- 01-io: Trim ASCII whitespace, reject empty input, emit greeting,
-- Unicode codepoint count, and ASCII-whitespace-delimited word count.
WITH RECURSIVE
ws(chars) AS (
    SELECT ' ' || char(9) || char(10) || char(13)
),
base AS (
    SELECT
        trim(COALESCE((SELECT v FROM _params WHERE k = 'input'), ''), ws.chars) AS trimmed
    FROM ws
),
normalized AS (
    SELECT
        trimmed,
        length(trimmed) AS char_count,
        replace(replace(replace(trimmed, char(9), ' '), char(10), ' '), char(13), ' ') AS norm
    FROM base
),
idx(i) AS (
    SELECT 1 FROM normalized WHERE char_count > 0
    UNION ALL
    SELECT i + 1 FROM idx, normalized WHERE i < normalized.char_count
),
word_stats AS (
    SELECT COUNT(*) AS word_count
    FROM idx, normalized
    WHERE substr(normalized.norm, idx.i, 1) != ' '
      AND (idx.i = 1 OR substr(normalized.norm, idx.i - 1, 1) = ' ')
),
out_rows(ord, line) AS (
    SELECT 1, 'E:Error: input must not be empty'
    FROM normalized
    WHERE char_count = 0

    UNION ALL
    SELECT 1, 'O:' || replace('Hello, ' || trimmed || ', nice to meet you!', char(10), char(10) || 'O:')
    FROM normalized
    WHERE char_count > 0

    UNION ALL
    SELECT 2, 'O:Characters: ' || char_count
    FROM normalized
    WHERE char_count > 0

    UNION ALL
    SELECT 3, 'O:Words: ' || word_stats.word_count
    FROM normalized, word_stats
    WHERE char_count > 0
)
SELECT line FROM out_rows ORDER BY ord;
