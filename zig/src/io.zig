//! Exercise 01: I/O and Processing.
const std = @import("std");
const Io = std.Io;

pub const ascii_ws = " \t\n\r";

pub const Error = error{
    EmptyInput,
};

pub const Summary = struct {
    trimmed: []const u8,
    char_count: usize,
    word_count: usize,
};

pub fn isAsciiWhitespace(ch: u8) bool {
    return ch == ' ' or ch == '\t' or ch == '\n' or ch == '\r';
}

pub fn countCodepoints(text: []const u8) usize {
    return std.unicode.utf8CountCodepoints(text) catch text.len;
}

pub fn analyze(raw: []const u8) Error!Summary {
    const trimmed = std.mem.trim(u8, raw, ascii_ws);
    if (trimmed.len == 0) return error.EmptyInput;

    var word_count: usize = 0;
    var in_word = false;
    for (trimmed) |ch| {
        if (isAsciiWhitespace(ch)) {
            in_word = false;
        } else if (!in_word) {
            word_count += 1;
            in_word = true;
        }
    }

    return .{
        .trimmed = trimmed,
        .char_count = countCodepoints(trimmed),
        .word_count = word_count,
    };
}

pub fn writeSummary(writer: *Io.Writer, summary: Summary) Io.Writer.Error!void {
    try writer.print("Hello, {s}, nice to meet you!\n", .{summary.trimmed});
    try writer.print("Characters: {d}\n", .{summary.char_count});
    try writer.print("Words: {d}\n", .{summary.word_count});
}

test "analyze trims whitespace and counts codepoints and words" {
    const s = try analyze("  Ada   Lovelace\n\t ");
    try std.testing.expectEqualStrings("Ada   Lovelace", s.trimmed);
    try std.testing.expectEqual(@as(usize, 14), s.char_count);
    try std.testing.expectEqual(@as(usize, 2), s.word_count);
}

test "analyze counts Unicode codepoints accurately" {
    const s = try analyze("  café 🌍\n");
    try std.testing.expectEqualStrings("café 🌍", s.trimmed);
    try std.testing.expectEqual(@as(usize, 6), s.char_count);
    try std.testing.expectEqual(@as(usize, 2), s.word_count);
}

test "analyze rejects empty or whitespace-only input" {
    try std.testing.expectError(error.EmptyInput, analyze(""));
    try std.testing.expectError(error.EmptyInput, analyze(" \t\r\n "));
}
