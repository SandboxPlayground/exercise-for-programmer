//! Root module re-exporting all 5 exercise implementations.
const std = @import("std");

pub const io = @import("io.zig");
pub const validate = @import("validate.zig");
pub const calc = @import("calc.zig");
pub const files = @import("files.zig");
pub const todo = @import("todo.zig");

test {
    std.testing.refAllDecls(@This());
}
