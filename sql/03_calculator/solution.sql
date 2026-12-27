-- 03-calculator: Pure SQL arithmetic tokenizer, Shunting-Yard parser,
-- and RPN stack evaluator using recursive CTEs.
WITH RECURSIVE
ws(chars) AS (
    SELECT ' ' || char(9) || char(10) || char(13)
),
ops(op, prec, is_left) AS (
    VALUES
        ('+', 1, 1),
        ('-', 1, 1),
        ('*', 2, 1),
        ('/', 2, 1),
        ('u', 3, 0),
        ('p', 3, 0)
),
src AS (
    SELECT
        COALESCE((SELECT v FROM _params WHERE k = 'expr'), '') AS expr,
        length(COALESCE((SELECT v FROM _params WHERE k = 'expr'), '')) AS len,
        trim(COALESCE((SELECT v FROM _params WHERE k = 'expr'), ''), ws.chars) = '' AS is_empty
    FROM ws
),
-- Stage 1: Lexical scan + immediate adjacent-token grammar validation.
lex(pos, tok_idx, tok_kind, tok_val, prev_kind, err) AS (
    SELECT 1, 0, 'START', '', 'START', NULL
    FROM src
    WHERE NOT src.is_empty

    UNION ALL

    SELECT
        CASE
            WHEN substr(src.expr, lex.pos, 1) IN (' ', char(9), char(10), char(13)) THEN
                lex.pos + (length(substr(src.expr, lex.pos)) - length(ltrim(substr(src.expr, lex.pos), ws.chars)))
            WHEN (substr(src.expr, lex.pos, 1) >= '0' AND substr(src.expr, lex.pos, 1) <= '9')
                 OR substr(src.expr, lex.pos, 1) = '.' THEN
                lex.pos + (length(substr(src.expr, lex.pos)) - length(ltrim(substr(src.expr, lex.pos), '0123456789.')))
            ELSE lex.pos + 1
        END,
        CASE
            WHEN substr(src.expr, lex.pos, 1) IN (' ', char(9), char(10), char(13)) THEN lex.tok_idx
            ELSE lex.tok_idx + 1
        END,
        CASE
            WHEN substr(src.expr, lex.pos, 1) IN (' ', char(9), char(10), char(13)) THEN 'WS'
            WHEN (substr(src.expr, lex.pos, 1) >= '0' AND substr(src.expr, lex.pos, 1) <= '9')
                 OR substr(src.expr, lex.pos, 1) = '.' THEN 'NUM'
            WHEN substr(src.expr, lex.pos, 1) = '(' THEN 'LPAREN'
            WHEN substr(src.expr, lex.pos, 1) = ')' THEN 'RPAREN'
            WHEN substr(src.expr, lex.pos, 1) = '*' THEN 'MUL'
            WHEN substr(src.expr, lex.pos, 1) = '/' THEN 'DIV'
            WHEN substr(src.expr, lex.pos, 1) = '+' THEN
                CASE WHEN lex.prev_kind IN ('NUM', 'RPAREN') THEN 'PLUS' ELSE 'UPLUS' END
            WHEN substr(src.expr, lex.pos, 1) = '-' THEN
                CASE WHEN lex.prev_kind IN ('NUM', 'RPAREN') THEN 'MINUS' ELSE 'UMINUS' END
            ELSE 'BAD'
        END,
        CASE
            WHEN substr(src.expr, lex.pos, 1) IN (' ', char(9), char(10), char(13)) THEN ''
            WHEN (substr(src.expr, lex.pos, 1) >= '0' AND substr(src.expr, lex.pos, 1) <= '9')
                 OR substr(src.expr, lex.pos, 1) = '.' THEN
                substr(
                    src.expr,
                    lex.pos,
                    length(substr(src.expr, lex.pos)) - length(ltrim(substr(src.expr, lex.pos), '0123456789.'))
                )
            WHEN substr(src.expr, lex.pos, 1) = '+' THEN
                CASE WHEN lex.prev_kind IN ('NUM', 'RPAREN') THEN '+' ELSE 'p' END
            WHEN substr(src.expr, lex.pos, 1) = '-' THEN
                CASE WHEN lex.prev_kind IN ('NUM', 'RPAREN') THEN '-' ELSE 'u' END
            ELSE substr(src.expr, lex.pos, 1)
        END,
        CASE
            WHEN substr(src.expr, lex.pos, 1) IN (' ', char(9), char(10), char(13)) THEN lex.prev_kind
            WHEN (substr(src.expr, lex.pos, 1) >= '0' AND substr(src.expr, lex.pos, 1) <= '9')
                 OR substr(src.expr, lex.pos, 1) = '.' THEN 'NUM'
            WHEN substr(src.expr, lex.pos, 1) = '(' THEN 'LPAREN'
            WHEN substr(src.expr, lex.pos, 1) = ')' THEN 'RPAREN'
            WHEN substr(src.expr, lex.pos, 1) = '*' THEN 'MUL'
            WHEN substr(src.expr, lex.pos, 1) = '/' THEN 'DIV'
            WHEN substr(src.expr, lex.pos, 1) = '+' THEN
                CASE WHEN lex.prev_kind IN ('NUM', 'RPAREN') THEN 'PLUS' ELSE 'UPLUS' END
            WHEN substr(src.expr, lex.pos, 1) = '-' THEN
                CASE WHEN lex.prev_kind IN ('NUM', 'RPAREN') THEN 'MINUS' ELSE 'UMINUS' END
            ELSE 'BAD'
        END,
        CASE
            WHEN substr(src.expr, lex.pos, 1) IN (' ', char(9), char(10), char(13)) THEN NULL
            WHEN (substr(src.expr, lex.pos, 1) >= '0' AND substr(src.expr, lex.pos, 1) <= '9')
                 OR substr(src.expr, lex.pos, 1) = '.' THEN
                CASE
                    WHEN lex.prev_kind IN ('NUM', 'RPAREN') THEN 'Error: invalid expression'
                    ELSE NULL
                END
            WHEN substr(src.expr, lex.pos, 1) = '(' THEN
                CASE WHEN lex.prev_kind IN ('NUM', 'RPAREN') THEN 'Error: invalid expression' ELSE NULL END
            WHEN substr(src.expr, lex.pos, 1) IN (')', '*', '/') THEN
                CASE WHEN lex.prev_kind NOT IN ('NUM', 'RPAREN') THEN 'Error: invalid expression' ELSE NULL END
            WHEN substr(src.expr, lex.pos, 1) IN ('+', '-') THEN NULL
            ELSE 'Error: invalid expression'
        END
    FROM lex
    JOIN src ON lex.err IS NULL AND lex.pos <= src.len
    JOIN ws
),
toks AS (
    SELECT tok_idx AS idx, tok_kind AS kind, tok_val AS val
    FROM lex
    WHERE tok_kind NOT IN ('START', 'WS') AND err IS NULL
),
-- Validate number literal shapes (reject '.', trailing '.', or multiple '.') cleanly post-lex.
bad_num AS (
    SELECT 1 AS bad
    FROM toks
    WHERE kind = 'NUM'
      AND (
          val = '.'
          OR substr(val, -1, 1) = '.'
          OR length(val) - length(replace(val, '.', '')) > 1
      )
    LIMIT 1
),
lex_status AS (
    SELECT
        CASE
            WHEN (SELECT is_empty FROM src) THEN 'Error: empty expression'
            WHEN EXISTS (SELECT 1 FROM lex WHERE err IS NOT NULL) THEN
                (SELECT err FROM lex WHERE err IS NOT NULL LIMIT 1)
            WHEN EXISTS (SELECT 1 FROM bad_num) THEN 'Error: invalid expression'
            WHEN (SELECT COUNT(*) FROM toks) = 0 THEN 'Error: empty expression'
            WHEN (SELECT kind FROM toks ORDER BY idx DESC LIMIT 1) NOT IN ('NUM', 'RPAREN') THEN
                'Error: invalid expression'
            ELSE NULL
        END AS err
),
-- Stage 2: Shunting-Yard conversion from infix tokens to RPN stream.
-- op_stack holds 1-char operator codes with top at index 1.
sy(step, idx, op_stack, emitted, done, err) AS (
    SELECT 0, 1, '', NULL, 0, NULL
    FROM lex_status
    WHERE lex_status.err IS NULL

    UNION ALL

    SELECT
        sy.step + 1,
        CASE
            WHEN toks.idx IS NULL THEN sy.idx
            WHEN toks.kind IN ('NUM', 'LPAREN') THEN sy.idx + 1
            WHEN toks.kind = 'RPAREN' THEN
                CASE WHEN substr(sy.op_stack, 1, 1) = '(' THEN sy.idx + 1 ELSE sy.idx END
            WHEN top_op.prec > cur_op.prec OR (top_op.prec = cur_op.prec AND cur_op.is_left = 1) THEN sy.idx
            ELSE sy.idx + 1
        END,
        CASE
            WHEN toks.idx IS NULL THEN
                CASE WHEN sy.op_stack = '' THEN '' ELSE substr(sy.op_stack, 2) END
            WHEN toks.kind = 'NUM' THEN sy.op_stack
            WHEN toks.kind = 'LPAREN' THEN '(' || sy.op_stack
            WHEN toks.kind = 'RPAREN' THEN
                CASE WHEN sy.op_stack = '' THEN '' ELSE substr(sy.op_stack, 2) END
            WHEN top_op.prec > cur_op.prec OR (top_op.prec = cur_op.prec AND cur_op.is_left = 1) THEN
                substr(sy.op_stack, 2)
            ELSE toks.val || sy.op_stack
        END,
        CASE
            WHEN toks.idx IS NULL THEN
                CASE WHEN sy.op_stack = '' OR substr(sy.op_stack, 1, 1) = '(' THEN NULL ELSE substr(sy.op_stack, 1, 1) END
            WHEN toks.kind = 'NUM' THEN toks.val
            WHEN toks.kind = 'LPAREN' THEN NULL
            WHEN toks.kind = 'RPAREN' THEN
                CASE WHEN sy.op_stack = '' OR substr(sy.op_stack, 1, 1) = '(' THEN NULL ELSE substr(sy.op_stack, 1, 1) END
            WHEN top_op.prec > cur_op.prec OR (top_op.prec = cur_op.prec AND cur_op.is_left = 1) THEN
                substr(sy.op_stack, 1, 1)
            ELSE NULL
        END,
        CASE WHEN toks.idx IS NULL AND sy.op_stack = '' THEN 1 ELSE 0 END,
        CASE
            WHEN toks.idx IS NULL AND substr(sy.op_stack, 1, 1) = '(' THEN 'Error: invalid expression'
            WHEN toks.kind = 'RPAREN' AND sy.op_stack = '' THEN 'Error: invalid expression'
            ELSE NULL
        END
    FROM sy
    LEFT JOIN toks ON toks.idx = sy.idx
    LEFT JOIN ops AS top_op ON top_op.op = substr(sy.op_stack, 1, 1)
    LEFT JOIN ops AS cur_op ON cur_op.op = toks.val
    WHERE sy.done = 0 AND sy.err IS NULL
),
sy_err AS (
    SELECT err FROM sy WHERE err IS NOT NULL LIMIT 1
),
rpn_toks AS (
    SELECT ROW_NUMBER() OVER (ORDER BY step) AS ridx, emitted AS tok
    FROM sy
    WHERE emitted IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM sy_err)
),
rpn_meta AS (
    SELECT COUNT(*) AS n FROM rpn_toks
),
-- Stage 3: RPN stack evaluation using IEEE-754 double precision.
-- stack stores '|'-delimited REAL strings with top at index 1.
eval(ridx, stack, err) AS (
    SELECT 1, '', NULL
    FROM lex_status
    WHERE lex_status.err IS NULL
      AND NOT EXISTS (SELECT 1 FROM sy_err)
      AND (SELECT n FROM rpn_meta) > 0

    UNION ALL

    SELECT
        eval.ridx + 1,
        CASE
            WHEN rpn_toks.tok = 'u' THEN
                CASE
                    WHEN eval.stack = '' THEN ''
                    WHEN instr(eval.stack, '|') = 0 THEN
                        printf('%.17g', -CAST(eval.stack AS REAL))
                    ELSE
                        printf('%.17g', -CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL))
                        || '|' || substr(eval.stack, instr(eval.stack, '|') + 1)
                END
            WHEN rpn_toks.tok = 'p' THEN eval.stack
            WHEN rpn_toks.tok IN ('+', '-', '*', '/') THEN
                CASE
                    WHEN instr(eval.stack, '|') = 0 THEN ''
                    WHEN rpn_toks.tok = '/' AND CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL) = 0.0 THEN ''
                    ELSE
                        printf(
                            '%.17g',
                            CASE rpn_toks.tok
                                WHEN '+' THEN
                                    CAST(
                                        CASE
                                            WHEN instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') = 0
                                            THEN substr(eval.stack, instr(eval.stack, '|') + 1)
                                            ELSE substr(
                                                substr(eval.stack, instr(eval.stack, '|') + 1),
                                                1,
                                                instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') - 1
                                            )
                                        END AS REAL
                                    ) + CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL)
                                WHEN '-' THEN
                                    CAST(
                                        CASE
                                            WHEN instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') = 0
                                            THEN substr(eval.stack, instr(eval.stack, '|') + 1)
                                            ELSE substr(
                                                substr(eval.stack, instr(eval.stack, '|') + 1),
                                                1,
                                                instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') - 1
                                            )
                                        END AS REAL
                                    ) - CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL)
                                WHEN '*' THEN
                                    CAST(
                                        CASE
                                            WHEN instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') = 0
                                            THEN substr(eval.stack, instr(eval.stack, '|') + 1)
                                            ELSE substr(
                                                substr(eval.stack, instr(eval.stack, '|') + 1),
                                                1,
                                                instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') - 1
                                            )
                                        END AS REAL
                                    ) * CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL)
                                WHEN '/' THEN
                                    CAST(
                                        CASE
                                            WHEN instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') = 0
                                            THEN substr(eval.stack, instr(eval.stack, '|') + 1)
                                            ELSE substr(
                                                substr(eval.stack, instr(eval.stack, '|') + 1),
                                                1,
                                                instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') - 1
                                            )
                                        END AS REAL
                                    ) / CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL)
                            END
                        )
                        || CASE
                            WHEN instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') = 0 THEN ''
                            ELSE '|' || substr(
                                substr(eval.stack, instr(eval.stack, '|') + 1),
                                instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') + 1
                            )
                        END
                END
            ELSE
                CASE
                    WHEN eval.stack = '' THEN printf('%.17g', CAST(rpn_toks.tok AS REAL))
                    ELSE printf('%.17g', CAST(rpn_toks.tok AS REAL)) || '|' || eval.stack
                END
        END,
        CASE
            WHEN rpn_toks.tok IN ('u', 'p') AND eval.stack = '' THEN 'Error: invalid expression'
            WHEN rpn_toks.tok IN ('+', '-', '*', '/') AND instr(eval.stack, '|') = 0 THEN 'Error: invalid expression'
            WHEN rpn_toks.tok = '/' AND CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL) = 0.0 THEN
                'Error: division by zero'
            WHEN rpn_toks.tok IN ('+', '-', '*', '/')
                 AND (
                     CASE rpn_toks.tok
                         WHEN '+' THEN
                             CAST(
                                 CASE
                                     WHEN instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') = 0
                                     THEN substr(eval.stack, instr(eval.stack, '|') + 1)
                                     ELSE substr(
                                         substr(eval.stack, instr(eval.stack, '|') + 1),
                                         1,
                                         instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') - 1
                                     )
                                 END AS REAL
                             ) + CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL)
                         WHEN '-' THEN
                             CAST(
                                 CASE
                                     WHEN instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') = 0
                                     THEN substr(eval.stack, instr(eval.stack, '|') + 1)
                                     ELSE substr(
                                         substr(eval.stack, instr(eval.stack, '|') + 1),
                                         1,
                                         instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') - 1
                                     )
                                 END AS REAL
                             ) - CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL)
                         WHEN '*' THEN
                             CAST(
                                 CASE
                                     WHEN instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') = 0
                                     THEN substr(eval.stack, instr(eval.stack, '|') + 1)
                                     ELSE substr(
                                         substr(eval.stack, instr(eval.stack, '|') + 1),
                                         1,
                                         instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') - 1
                                     )
                                 END AS REAL
                             ) * CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL)
                         WHEN '/' THEN
                             CAST(
                                 CASE
                                     WHEN instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') = 0
                                     THEN substr(eval.stack, instr(eval.stack, '|') + 1)
                                     ELSE substr(
                                         substr(eval.stack, instr(eval.stack, '|') + 1),
                                         1,
                                         instr(substr(eval.stack, instr(eval.stack, '|') + 1), '|') - 1
                                     )
                                 END AS REAL
                             ) / CAST(substr(eval.stack, 1, instr(eval.stack, '|') - 1) AS REAL)
                     END IN (9e999, -9e999)
                 ) THEN 'Error: numeric overflow'
            WHEN rpn_toks.tok NOT IN ('u', 'p', '+', '-', '*', '/')
                 AND (CAST(rpn_toks.tok AS REAL) = 9e999 OR CAST(rpn_toks.tok AS REAL) = -9e999) THEN
                'Error: numeric overflow'
            ELSE NULL
        END
    FROM eval
    JOIN rpn_toks ON rpn_toks.ridx = eval.ridx
    WHERE eval.err IS NULL
),
eval_final AS (
    SELECT stack, err
    FROM eval
    ORDER BY ridx DESC
    LIMIT 1
),
final_val AS (
    SELECT
        CASE
            WHEN (SELECT err FROM lex_status) IS NOT NULL THEN (SELECT err FROM lex_status)
            WHEN EXISTS (SELECT 1 FROM sy_err) THEN (SELECT err FROM sy_err)
            WHEN (SELECT err FROM eval_final) IS NOT NULL THEN (SELECT err FROM eval_final)
            WHEN (SELECT stack FROM eval_final) IS NULL
                 OR (SELECT stack FROM eval_final) = ''
                 OR instr((SELECT stack FROM eval_final), '|') != 0 THEN 'Error: invalid expression'
            WHEN (SELECT stack FROM eval_final) IN ('Inf', '-Inf', 'inf', '-inf', 'NaN', 'nan')
                 OR CAST((SELECT stack FROM eval_final) AS REAL) = 9e999
                 OR CAST((SELECT stack FROM eval_final) AS REAL) = -9e999 THEN 'Error: numeric overflow'
            ELSE NULL
        END AS err,
        CAST((SELECT stack FROM eval_final) AS REAL) AS num
)
SELECT
    CASE
        WHEN err IS NOT NULL THEN 'E:' || err
        WHEN rtrim(rtrim(printf('%.10f', num), '0'), '.') = '-0' THEN 'O:0'
        ELSE 'O:' || rtrim(rtrim(printf('%.10f', num), '0'), '.')
    END
FROM final_val;
