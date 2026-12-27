//! Exercise 02: Validate Input (non-short-circuiting employee record validator).
const std = @import("std");
const io_mod = @import("io.zig");

pub const ValidationResult = struct {
    messages: [4][]const u8 = undefined,
    len: usize = 0,

    pub fn errors(self: *const ValidationResult) []const []const u8 {
        return self.messages[0..self.len];
    }

    pub fn isValid(self: *const ValidationResult) bool {
        return self.len == 0;
    }

    fn push(self: *ValidationResult, msg: []const u8) void {
        self.messages[self.len] = msg;
        self.len += 1;
    }
};

fn isAsciiDigit(ch: u8) bool {
    return ch >= '0' and ch <= '9';
}

fn isAsciiUpper(ch: u8) bool {
    return ch >= 'A' and ch <= 'Z';
}

fn isValidZip(zip_code: []const u8) bool {
    if (zip_code.len != 5) return false;
    for (zip_code) |ch| {
        if (!isAsciiDigit(ch)) return false;
    }
    return true;
}

fn isValidEmployeeId(employee_id: []const u8) bool {
    if (employee_id.len != 7) return false;
    return isAsciiUpper(employee_id[0]) and
        isAsciiUpper(employee_id[1]) and
        employee_id[2] == '-' and
        isAsciiDigit(employee_id[3]) and
        isAsciiDigit(employee_id[4]) and
        isAsciiDigit(employee_id[5]) and
        isAsciiDigit(employee_id[6]);
}

pub fn validateEmployee(
    first_name: []const u8,
    last_name: []const u8,
    zip_code: []const u8,
    employee_id: []const u8,
) ValidationResult {
    var result: ValidationResult = .{};

    const trimmed_first = std.mem.trim(u8, first_name, io_mod.ascii_ws);
    if (trimmed_first.len == 0) {
        result.push("first_name: must not be empty");
    } else if (io_mod.countCodepoints(trimmed_first) < 2) {
        result.push("first_name: must be at least 2 characters");
    }

    const trimmed_last = std.mem.trim(u8, last_name, io_mod.ascii_ws);
    if (trimmed_last.len == 0) {
        result.push("last_name: must not be empty");
    } else if (io_mod.countCodepoints(trimmed_last) < 2) {
        result.push("last_name: must be at least 2 characters");
    }

    if (!isValidZip(zip_code)) {
        result.push("zip_code: must be exactly 5 digits");
    }

    if (!isValidEmployeeId(employee_id)) {
        result.push("employee_id: must match AA-1234");
    }

    return result;
}

test "validateEmployee accepts valid record" {
    const res = validateEmployee("Ada", "Lovelace", "94107", "AL-1843");
    try std.testing.expect(res.isValid());
}

test "validateEmployee collects all errors without short-circuiting" {
    const res = validateEmployee("A", "   ", "1234", "aa-1234");
    try std.testing.expect(!res.isValid());
    const errs = res.errors();
    try std.testing.expectEqual(@as(usize, 4), errs.len);
    try std.testing.expectEqualStrings("first_name: must be at least 2 characters", errs[0]);
    try std.testing.expectEqualStrings("last_name: must not be empty", errs[1]);
    try std.testing.expectEqualStrings("zip_code: must be exactly 5 digits", errs[2]);
    try std.testing.expectEqualStrings("employee_id: must match AA-1234", errs[3]);
}

test "validateEmployee checks Unicode codepoint length and exact zip/id" {
    try std.testing.expect(!validateEmployee("é", "Li", "94107", "AB-1234").isValid());
    try std.testing.expect(validateEmployee("Éa", "Li", "94107", "AB-1234").isValid());
    try std.testing.expect(!validateEmployee("Ada", "Li", " 94107", "AB-1234").isValid());
    try std.testing.expect(!validateEmployee("Ada", "Li", "94107", " AB-1234").isValid());
}
