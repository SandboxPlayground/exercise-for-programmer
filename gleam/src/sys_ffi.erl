-module(sys_ffi).
-export([
    get_args/0,
    read_stdin/0,
    eprintln/1,
    halt_code/1,
    read_file_bytes/1,
    read_file_optional/1,
    write_file/2,
    parse_float_safe/1,
    safe_add/2,
    safe_sub/2,
    safe_mul/2,
    safe_div/2,
    format_float_10/1
]).

get_args() ->
    Raw = init:get_plain_arguments(),
    Args = case Raw of
        [First | Rest] ->
            try escript:script_name() of
                First -> Rest;
                _ -> Raw
            catch
                _:_ -> Raw
            end;
        [] -> []
    end,
    [unicode:characters_to_binary(A) || A <- Args].

read_stdin() ->
    _ = io:setopts(standard_io, [binary, {encoding, utf8}]),
    read_stdin_loop([]).

read_stdin_loop(Acc) ->
    case io:get_chars(standard_io, "", 4096) of
        eof -> iolist_to_binary(lists:reverse(Acc));
        {error, _} -> iolist_to_binary(lists:reverse(Acc));
        Data -> read_stdin_loop([Data | Acc])
    end.

eprintln(Msg) ->
    io:put_chars(standard_error, [Msg, <<"\n">>]),
    nil.

halt_code(Code) ->
    erlang:halt(Code).

read_file_bytes(Path) ->
    case file:read_file(Path) of
        {ok, Bin} -> {ok, Bin};
        {error, Reason} -> {error, atom_to_binary(Reason, utf8)}
    end.

read_file_optional(Path) ->
    case file:read_file(Path) of
        {ok, Bin} -> {ok, {some, Bin}};
        {error, enoent} -> {ok, none};
        {error, Reason} -> {error, atom_to_binary(Reason, utf8)}
    end.

write_file(Path, Content) ->
    case file:write_file(Path, Content) of
        ok -> {ok, nil};
        {error, Reason} -> {error, atom_to_binary(Reason, utf8)}
    end.

parse_float_safe(Bin) ->
    %% Erlang's binary_to_float requires a decimal point and leading digit.
    Norm = case binary:match(Bin, <<".">>) of
        nomatch -> <<Bin/binary, ".0">>;
        {0, 1} -> <<"0", Bin/binary>>;
        _ -> Bin
    end,
    try
        {ok, binary_to_float(Norm)}
    catch
        error:badarg -> {error, nil}
    end.

safe_add(A, B) ->
    try {ok, A + B} catch error:badarith -> {error, nil} end.

safe_sub(A, B) ->
    try {ok, A - B} catch error:badarith -> {error, nil} end.

safe_mul(A, B) ->
    try {ok, A * B} catch error:badarith -> {error, nil} end.

safe_div(A, B) ->
    try {ok, A / B} catch error:badarith -> {error, nil} end.

format_float_10(Val) ->
    try
        B = float_to_binary(Val, [{decimals, 10}, compact]),
        S = case binary:match(B, <<".0">>) of
            {Pos, 2} when Pos + 2 =:= byte_size(B) -> binary:part(B, 0, Pos);
            _ -> B
        end,
        Norm = case S of
            <<"-0">> -> <<"0">>;
            _ -> S
        end,
        {ok, Norm}
    catch
        error:badarg -> {error, nil}
    end.
