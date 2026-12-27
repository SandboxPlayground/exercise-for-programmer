//! Exercise 03: Simple Calculator (recursive-descent parser & evaluator).
const std = @import("std");
const io_mod = @import("io.zig");

pub const Error = error{
    EmptyExpression,
    InvalidExpression,
    DivisionByZero,
    NumericOverflow,
};

const Parser = struct {
    src: []const u8,
    pos: usize = 0,

    fn skipWs(self: *Parser) void {
        while (self.pos < self.src.len and io_mod.isAsciiWhitespace(self.src[self.pos])) {
            self.pos += 1;
        }
    }

    fn peek(self: *Parser) ?u8 {
        self.skipWs();
        if (self.pos >= self.src.len) return null;
        return self.src[self.pos];
    }

    fn parseExpr(self: *Parser) Error!f64 {
        var acc = try self.parseTerm();
        while (self.peek()) |ch| {
            if (ch == '+' or ch == '-') {
                self.pos += 1;
                const rhs = try self.parseTerm();
                acc = if (ch == '+') acc + rhs else acc - rhs;
                try checkFinite(acc);
            } else {
                break;
            }
        }
        return acc;
    }

    fn parseTerm(self: *Parser) Error!f64 {
        var acc = try self.parseUnary();
        while (self.peek()) |ch| {
            if (ch == '*' or ch == '/') {
                self.pos += 1;
                const rhs = try self.parseUnary();
                if (ch == '/') {
                    if (rhs == 0.0) return error.DivisionByZero;
                    acc = acc / rhs;
                } else {
                    acc = acc * rhs;
                }
                try checkFinite(acc);
            } else {
                break;
            }
        }
        return acc;
    }

    fn parseUnary(self: *Parser) Error!f64 {
        const ch = self.peek() orelse return error.InvalidExpression;
        if (ch == '-') {
            self.pos += 1;
            const v = try self.parseUnary();
            return -v;
        }
        if (ch == '+') {
            self.pos += 1;
            return try self.parseUnary();
        }
        return self.parsePrimary();
    }

    fn parsePrimary(self: *Parser) Error!f64 {
        const ch = self.peek() orelse return error.InvalidExpression;
        if (ch == '(') {
            self.pos += 1;
            const inner = try self.parseExpr();
            if (self.peek() != @as(?u8, ')')) return error.InvalidExpression;
            self.pos += 1;
            return inner;
        }
        if ((ch >= '0' and ch <= '9') or ch == '.') {
            return self.parseNumber();
        }
        return error.InvalidExpression;
    }

    fn parseNumber(self: *Parser) Error!f64 {
        self.skipWs();
        const start = self.pos;
        var dots: usize = 0;
        var digits: usize = 0;

        while (self.pos < self.src.len) {
            const c = self.src[self.pos];
            if (c >= '0' and c <= '9') {
                digits += 1;
                self.pos += 1;
            } else if (c == '.') {
                dots += 1;
                self.pos += 1;
            } else {
                break;
            }
        }

        const slice = self.src[start..self.pos];
        if (digits == 0 or dots > 1 or slice[slice.len - 1] == '.') {
            return error.InvalidExpression;
        }

        const val = std.fmt.parseFloat(f64, slice) catch return error.InvalidExpression;
        try checkFinite(val);
        return val;
    }
};

fn checkFinite(val: f64) Error!void {
    if (std.math.isNan(val) or std.math.isInf(val)) {
        return error.NumericOverflow;
    }
}

pub fn evaluate(expr: []const u8) Error!f64 {
    if (std.mem.trim(u8, expr, io_mod.ascii_ws).len == 0) {
        return error.EmptyExpression;
    }
    var parser: Parser = .{ .src = expr };
    const result = try parser.parseExpr();
    if (parser.peek() != null) return error.InvalidExpression;
    try checkFinite(result);
    return result;
}

/// Format an f64 to 10 decimal places, stripping trailing zeros/dot and normalizing -0 to 0.
pub fn formatResult(buf: []u8, value: f64) ![]const u8 {
    try checkFinite(value);
    const raw = try std.fmt.bufPrint(buf, "{d:.10}", .{value});
    var end = raw.len;
    while (end > 0 and raw[end - 1] == '0') : (end -= 1) {}
    if (end > 0 and raw[end - 1] == '.') end -= 1;
    const trimmed = raw[0..end];
    if (std.mem.eql(u8, trimmed, "-0") or trimmed.len == 0) return "0";
    return trimmed;
}

pub fn evaluateFormatted(buf: []u8, expr: []const u8) ![]const u8 {
    const val = try evaluate(expr);
    return formatResult(buf, val);
}

test "evaluate precedence, grouping, associativity, unary signs, decimals" {
    var buf: [512]u8 = undefined;
    try std.testing.expectEqualStrings("14", try evaluateFormatted(&buf, "2 + 3 * 4"));
    try std.testing.expectEqualStrings("20", try evaluateFormatted(&buf, "(2 + 3) * 4"));
    try std.testing.expectEqualStrings("5", try evaluateFormatted(&buf, "10 - 3 - 2"));
    try std.testing.expectEqualStrings("2", try evaluateFormatted(&buf, "24 / 6 / 2"));
    try std.testing.expectEqualStrings("2.5", try evaluateFormatted(&buf, "10 / 4"));
    try std.testing.expectEqualStrings("0.3", try evaluateFormatted(&buf, "0.1 + 0.2"));
    try std.testing.expectEqualStrings("0.3333333333", try evaluateFormatted(&buf, "1 / 3"));
    try std.testing.expectEqualStrings("-3", try evaluateFormatted(&buf, "-3"));
    try std.testing.expectEqualStrings("3", try evaluateFormatted(&buf, "--3"));
    try std.testing.expectEqualStrings("-20", try evaluateFormatted(&buf, "-(2 + 3) * 4"));
    try std.testing.expectEqualStrings("-6", try evaluateFormatted(&buf, "2 * -3"));
    try std.testing.expectEqualStrings("13", try evaluateFormatted(&buf, "10 - -3"));
    try std.testing.expectEqualStrings("1", try evaluateFormatted(&buf, ".5 + .5"));
    try std.testing.expectEqualStrings("0", try evaluateFormatted(&buf, "0 * -5"));
}

test "evaluate rejects empty, div by zero, syntax errors, and overflow" {
    try std.testing.expectError(error.EmptyExpression, evaluate("   "));
    try std.testing.expectError(error.DivisionByZero, evaluate("1 / 0"));
    try std.testing.expectError(error.DivisionByZero, evaluate("1 / (2 - 2)"));
    try std.testing.expectError(error.InvalidExpression, evaluate("(1 + 2"));
    try std.testing.expectError(error.InvalidExpression, evaluate("1 + 2)"));
    try std.testing.expectError(error.InvalidExpression, evaluate("()"));
    try std.testing.expectError(error.InvalidExpression, evaluate("1 2"));
    try std.testing.expectError(error.InvalidExpression, evaluate("1.2.3"));
    try std.testing.expectError(error.InvalidExpression, evaluate("5."));
    try std.testing.expectError(error.InvalidExpression, evaluate("1 +"));
    try std.testing.expectError(error.InvalidExpression, evaluate("2 + a"));
    const zeros: [200]u8 = @splat('0');
    const huge = "1" ++ zeros ++ " * 1" ++ zeros;
    try std.testing.expectError(error.NumericOverflow, evaluate(huge));
}
