-- 05-todo: Persistent SQLite-backed todo manager (add, list, done, rm).
BEGIN IMMEDIATE;

CREATE TABLE IF NOT EXISTS todos (
    id   INTEGER PRIMARY KEY AUTOINCREMENT,
    done INTEGER NOT NULL DEFAULT 0 CHECK (done IN (0, 1)),
    text TEXT    NOT NULL
);

CREATE TEMP TABLE _ctx AS
SELECT
    COALESCE((SELECT v FROM _params WHERE k = 'cmd'), '') AS cmd,
    COALESCE((SELECT v FROM _params WHERE k = 'arg'), '') AS raw_arg,
    trim(
        COALESCE((SELECT v FROM _params WHERE k = 'arg'), ''),
        ' ' || char(9) || char(10) || char(13)
    ) AS trimmed_arg;

CREATE TEMP TABLE _parsed AS
SELECT
    cmd,
    raw_arg,
    trimmed_arg,
    (
        length(raw_arg) > 0
        AND raw_arg NOT GLOB '*[^0-9]*'
        AND length(ltrim(raw_arg, '0')) BETWEEN 1 AND 18
        AND CAST(raw_arg AS INTEGER) > 0
    ) AS valid_id,
    CASE
        WHEN length(raw_arg) > 0
             AND raw_arg NOT GLOB '*[^0-9]*'
             AND length(ltrim(raw_arg, '0')) BETWEEN 1 AND 18
        THEN CAST(raw_arg AS INTEGER)
        ELSE 0
    END AS target_id
FROM _ctx;

CREATE TEMP TABLE _target_state AS
SELECT
    p.cmd,
    p.raw_arg,
    p.trimmed_arg,
    p.valid_id,
    p.target_id,
    EXISTS (SELECT 1 FROM todos WHERE id = p.target_id) AS exists_before
FROM _parsed AS p;

CREATE TEMP TABLE _result (
    seq  INTEGER PRIMARY KEY AUTOINCREMENT,
    line TEXT NOT NULL
);

-- add
INSERT INTO _result (line)
SELECT 'E:Error: todo text must not be empty'
FROM _target_state
WHERE cmd = 'add' AND trimmed_arg = '';

INSERT INTO todos (text)
SELECT trimmed_arg
FROM _target_state
WHERE cmd = 'add' AND trimmed_arg != '';

INSERT INTO _result (line)
SELECT 'O:' || replace('Added #' || last_insert_rowid() || ': ' || trimmed_arg, char(10), char(10) || 'O:')
FROM _target_state
WHERE cmd = 'add' AND trimmed_arg != '';

-- done
INSERT INTO _result (line)
SELECT 'E:Error: invalid todo id: ' || raw_arg
FROM _target_state
WHERE cmd = 'done' AND NOT valid_id;

INSERT INTO _result (line)
SELECT 'E:Error: todo #' || target_id || ' not found'
FROM _target_state
WHERE cmd = 'done' AND valid_id AND NOT exists_before;

UPDATE todos
SET done = 1
WHERE id = (SELECT target_id FROM _target_state WHERE cmd = 'done' AND valid_id AND exists_before);

INSERT INTO _result (line)
SELECT 'O:Completed #' || target_id
FROM _target_state
WHERE cmd = 'done' AND valid_id AND exists_before;

-- rm
INSERT INTO _result (line)
SELECT 'E:Error: invalid todo id: ' || raw_arg
FROM _target_state
WHERE cmd = 'rm' AND NOT valid_id;

INSERT INTO _result (line)
SELECT 'E:Error: todo #' || target_id || ' not found'
FROM _target_state
WHERE cmd = 'rm' AND valid_id AND NOT exists_before;

DELETE FROM todos
WHERE id = (SELECT target_id FROM _target_state WHERE cmd = 'rm' AND valid_id AND exists_before);

INSERT INTO _result (line)
SELECT 'O:Removed #' || target_id
FROM _target_state
WHERE cmd = 'rm' AND valid_id AND exists_before;

-- list
INSERT INTO _result (line)
SELECT
    'O:' || replace(
        (CASE WHEN done = 1 THEN '[x]' ELSE '[ ]' END) || ' #' || id || ' ' || text,
        char(10),
        char(10) || 'O:'
    )
FROM todos
WHERE (SELECT cmd FROM _target_state) = 'list'
ORDER BY id ASC;

INSERT INTO _result (line)
SELECT 'O:(empty)'
FROM _target_state
WHERE cmd = 'list' AND NOT EXISTS (SELECT 1 FROM todos);

-- unknown command fallback
INSERT INTO _result (line)
SELECT 'E:Error: unknown todo command: ' || cmd
FROM _target_state
WHERE cmd NOT IN ('add', 'list', 'done', 'rm');

COMMIT;

SELECT line FROM _result ORDER BY seq ASC;
