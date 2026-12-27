//! Exercise 04: Work with Files (ASCII alphanumeric word frequency counter).
const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;

pub const WordCount = struct {
    word: []u8,
    count: usize,

    fn lessThan(_: void, a: WordCount, b: WordCount) bool {
        if (a.count != b.count) return a.count > b.count;
        return std.mem.order(u8, a.word, b.word) == .lt;
    }
};

fn toLowerAlnum(ch: u8) ?u8 {
    if ((ch >= 'a' and ch <= 'z') or (ch >= '0' and ch <= '9')) return ch;
    if (ch >= 'A' and ch <= 'Z') return ch + ('a' - 'A');
    return null;
}

pub fn deinitWordCounts(gpa: Allocator, items: []WordCount) void {
    for (items) |item| {
        gpa.free(item.word);
    }
    gpa.free(items);
}

pub fn countWords(gpa: Allocator, data: []const u8) Allocator.Error![]WordCount {
    var map: std.StringHashMapUnmanaged(usize) = .empty;
    defer {
        var it = map.keyIterator();
        while (it.next()) |key_ptr| {
            gpa.free(key_ptr.*);
        }
        map.deinit(gpa);
    }

    var token: std.ArrayList(u8) = .empty;
    defer token.deinit(gpa);

    for (data) |byte| {
        if (toLowerAlnum(byte)) |low| {
            try token.append(gpa, low);
        } else if (token.items.len > 0) {
            try recordToken(gpa, &map, token.items);
            token.clearRetainingCapacity();
        }
    }
    if (token.items.len > 0) {
        try recordToken(gpa, &map, token.items);
    }

    const result = try gpa.alloc(WordCount, map.count());
    var filled: usize = 0;
    errdefer {
        for (result[0..filled]) |item| gpa.free(item.word);
        gpa.free(result);
    }

    var it = map.iterator();
    while (it.next()) |entry| {
        const dup = try gpa.dupe(u8, entry.key_ptr.*);
        result[filled] = .{ .word = dup, .count = entry.value_ptr.* };
        filled += 1;
    }

    std.mem.sort(WordCount, result, {}, WordCount.lessThan);
    return result;
}

fn recordToken(
    gpa: Allocator,
    map: *std.StringHashMapUnmanaged(usize),
    word: []const u8,
) Allocator.Error!void {
    if (map.getPtr(word)) |count_ptr| {
        count_ptr.* += 1;
        return;
    }
    const owned = try gpa.dupe(u8, word);
    errdefer gpa.free(owned);
    try map.put(gpa, owned, 1);
}

pub fn writeCounts(writer: *Io.Writer, items: []const WordCount) Io.Writer.Error!void {
    for (items) |item| {
        try writer.print("{s}: {d}\n", .{ item.word, item.count });
    }
}

pub fn countFile(gpa: Allocator, io: Io, path: []const u8) ![]WordCount {
    const content = try Io.Dir.cwd().readFileAlloc(io, path, gpa, .limited(64 * 1024 * 1024));
    defer gpa.free(content);
    return countWords(gpa, content);
}

test "countWords normalizes case, splits non-alnum, and sorts deterministically" {
    const gpa = std.testing.allocator;
    const items = try countWords(gpa, "Badger, badger! Mushroom... badger's 2nd 2nd\n");
    defer deinitWordCounts(gpa, items);

    try std.testing.expectEqual(@as(usize, 4), items.len);
    try std.testing.expectEqualStrings("badger", items[0].word);
    try std.testing.expectEqual(@as(usize, 3), items[0].count);
    try std.testing.expectEqualStrings("2nd", items[1].word);
    try std.testing.expectEqual(@as(usize, 2), items[1].count);
    try std.testing.expectEqualStrings("mushroom", items[2].word);
    try std.testing.expectEqual(@as(usize, 1), items[2].count);
    try std.testing.expectEqualStrings("s", items[3].word);
    try std.testing.expectEqual(@as(usize, 1), items[3].count);
}

test "countWords handles empty and punctuation-only input" {
    const gpa = std.testing.allocator;
    const empty = try countWords(gpa, "");
    defer deinitWordCounts(gpa, empty);
    try std.testing.expectEqual(@as(usize, 0), empty.len);

    const punct = try countWords(gpa, "!!! --- \n\t ...");
    defer deinitWordCounts(gpa, punct);
    try std.testing.expectEqual(@as(usize, 0), punct.len);
}
