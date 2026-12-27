import gleam/option.{type Option}

@external(erlang, "sys_ffi", "get_args")
pub fn get_args() -> List(String)

@external(erlang, "sys_ffi", "read_stdin")
pub fn read_stdin() -> String

@external(erlang, "sys_ffi", "eprintln")
pub fn eprintln(msg: String) -> Nil

@external(erlang, "sys_ffi", "halt_code")
pub fn halt_code(code: Int) -> Nil

@external(erlang, "sys_ffi", "read_file_bytes")
pub fn read_file_bytes(path: String) -> Result(BitArray, String)

@external(erlang, "sys_ffi", "read_file_optional")
pub fn read_file_optional(path: String) -> Result(Option(BitArray), String)

@external(erlang, "sys_ffi", "write_file")
pub fn write_file(path: String, content: String) -> Result(Nil, String)

@external(erlang, "sys_ffi", "parse_float_safe")
pub fn parse_float_safe(text: String) -> Result(Float, Nil)

@external(erlang, "sys_ffi", "safe_add")
pub fn safe_add(a: Float, b: Float) -> Result(Float, Nil)

@external(erlang, "sys_ffi", "safe_sub")
pub fn safe_sub(a: Float, b: Float) -> Result(Float, Nil)

@external(erlang, "sys_ffi", "safe_mul")
pub fn safe_mul(a: Float, b: Float) -> Result(Float, Nil)

@external(erlang, "sys_ffi", "safe_div")
pub fn safe_div(a: Float, b: Float) -> Result(Float, Nil)

@external(erlang, "sys_ffi", "format_float_10")
pub fn format_float_10(value: Float) -> Result(String, Nil)
