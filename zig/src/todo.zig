//! Exercise 05: Persistent Todo List (add, list, done, rm).
const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const io_mod = @import("io.zig");

pub const Error = error{
    EmptyText,
    InvalidId,
    NotFound,
    CorruptStore,
};

pub const Item = struct {
    id: u64,
    done: bool,
    text: []u8,
};

pub const Store = struct {
    next_id: u64 = 1,
    items: std.ArrayList(Item) = .empty,

    pub fn deinit(self: *Store, gpa: Allocator) void {
        for (self.items.items) |item| {
            gpa.free(item.text);
        }
        self.items.deinit(gpa);
    }

    pub fn add(self: *Store, gpa: Allocator, raw_text: []const u8) !Item {
        const trimmed = std.mem.trim(u8, raw_text, io_mod.ascii_ws);
        if (trimmed.len == 0) return error.EmptyText;

        const id = self.next_id;
        const owned = try gpa.dupe(u8, trimmed);
        errdefer gpa.free(owned);

        const item: Item = .{ .id = id, .done = false, .text = owned };
        try self.items.append(gpa, item);
        self.next_id += 1;
        return item;
    }

    pub fn markDone(self: *Store, id: u64) Error!void {
        for (self.items.items) |*item| {
            if (item.id == id) {
                item.done = true;
                return;
            }
        }
        return error.NotFound;
    }

    pub fn remove(self: *Store, gpa: Allocator, id: u64) Error!void {
        for (self.items.items, 0..) |item, idx| {
            if (item.id == id) {
                gpa.free(item.text);
                _ = self.items.orderedRemove(idx);
                return;
            }
        }
        return error.NotFound;
    }

    pub fn writeList(self: *const Store, writer: *Io.Writer) Io.Writer.Error!void {
        if (self.items.items.len == 0) {
            try writer.writeAll("(empty)\n");
            return;
        }
        for (self.items.items) |item| {
            const mark: []const u8 = if (item.done) "x" else " ";
            try writer.print("[{s}] #{d} {s}\n", .{ mark, item.id, item.text });
        }
    }

    pub fn serialize(self: *const Store, gpa: Allocator) Allocator.Error![]u8 {
        var out: std.ArrayList(u8) = .empty;
        errdefer out.deinit(gpa);

        var header_buf: [64]u8 = undefined;
        const header = std.fmt.bufPrint(&header_buf, "next_id={d}\n", .{self.next_id}) catch unreachable;
        try out.appendSlice(gpa, header);

        for (self.items.items) |item| {
            var prefix_buf: [64]u8 = undefined;
            const done_flag: u8 = if (item.done) '1' else '0';
            const prefix = std.fmt.bufPrint(&prefix_buf, "{d}\t{c}\t", .{ item.id, done_flag }) catch unreachable;
            try out.appendSlice(gpa, prefix);
            try appendEscaped(&out, gpa, item.text);
            try out.append(gpa, '\n');
        }
        return out.toOwnedSlice(gpa);
    }

    pub fn parse(gpa: Allocator, data: []const u8) !Store {
        var store: Store = .{};
        errdefer store.deinit(gpa);

        if (data.len == 0) return store;

        var lines = std.mem.splitScalar(u8, data, '\n');
        const first = lines.next() orelse return store;
        if (!std.mem.startsWith(u8, first, "next_id=")) return error.CorruptStore;
        store.next_id = std.fmt.parseInt(u64, first["next_id=".len..], 10) catch return error.CorruptStore;
        if (store.next_id == 0) return error.CorruptStore;

        while (lines.next()) |line| {
            if (line.len == 0) continue;
            const tab1 = std.mem.indexOfScalar(u8, line, '\t') orelse return error.CorruptStore;
            const rest = line[tab1 + 1 ..];
            const tab2 = std.mem.indexOfScalar(u8, rest, '\t') orelse return error.CorruptStore;

            const id = std.fmt.parseInt(u64, line[0..tab1], 10) catch return error.CorruptStore;
            const done_str = rest[0..tab2];
            const done = if (std.mem.eql(u8, done_str, "1")) true else if (std.mem.eql(u8, done_str, "0")) false else return error.CorruptStore;
            const text = try unescape(gpa, rest[tab2 + 1 ..]);
            errdefer gpa.free(text);

            try store.items.append(gpa, .{ .id = id, .done = done, .text = text });
        }

        return store;
    }
};

pub fn parseId(raw: []const u8) Error!u64 {
    if (raw.len == 0) return error.InvalidId;
    for (raw) |ch| {
        if (ch < '0' or ch > '9') return error.InvalidId;
    }
    const sig = std.mem.trimStart(u8, raw, "0");
    if (sig.len == 0 or sig.len > 18) return error.InvalidId;
    return std.fmt.parseInt(u64, sig, 10) catch error.InvalidId;
}

fn appendEscaped(out: *std.ArrayList(u8), gpa: Allocator, text: []const u8) Allocator.Error!void {
    for (text) |ch| {
        switch (ch) {
            '\\' => try out.appendSlice(gpa, "\\\\"),
            '\t' => try out.appendSlice(gpa, "\\t"),
            '\n' => try out.appendSlice(gpa, "\\n"),
            '\r' => try out.appendSlice(gpa, "\\r"),
            else => try out.append(gpa, ch),
        }
    }
}

fn unescape(gpa: Allocator, escaped: []const u8) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);

    var i: usize = 0;
    while (i < escaped.len) : (i += 1) {
        if (escaped[i] == '\\') {
            i += 1;
            if (i >= escaped.len) return error.CorruptStore;
            switch (escaped[i]) {
                '\\' => try out.append(gpa, '\\'),
                't' => try out.append(gpa, '\t'),
                'n' => try out.append(gpa, '\n'),
                'r' => try out.append(gpa, '\r'),
                else => return error.CorruptStore,
            }
        } else {
            try out.append(gpa, escaped[i]);
        }
    }
    return out.toOwnedSlice(gpa);
}

pub fn loadFile(gpa: Allocator, io: Io, path: []const u8) !Store {
    const data = Io.Dir.cwd().readFileAlloc(io, path, gpa, .limited(16 * 1024 * 1024)) catch |err| switch (err) {
        error.FileNotFound => return .{},
        else => return err,
    };
    defer gpa.free(data);
    return Store.parse(gpa, data);
}

pub fn saveFile(gpa: Allocator, io: Io, path: []const u8, store: *const Store) !void {
    const serialized = try store.serialize(gpa);
    defer gpa.free(serialized);
    try Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = serialized });
}

test "store CRUD, monotonic IDs, and lossless roundtrip serialization" {
    const gpa = std.testing.allocator;
    var store: Store = .{};
    defer store.deinit(gpa);

    const a = try store.add(gpa, "  Buy milk\t& 'eggs' \\ now  ");
    try std.testing.expectEqual(@as(u64, 1), a.id);
    const b = try store.add(gpa, "Walk dog");
    try std.testing.expectEqual(@as(u64, 2), b.id);

    try store.markDone(1);
    try store.remove(gpa, 2);
    const c = try store.add(gpa, "Read book");
    try std.testing.expectEqual(@as(u64, 3), c.id);

    const encoded = try store.serialize(gpa);
    defer gpa.free(encoded);

    var reloaded = try Store.parse(gpa, encoded);
    defer reloaded.deinit(gpa);
    try std.testing.expectEqual(@as(u64, 4), reloaded.next_id);
    try std.testing.expectEqual(@as(usize, 2), reloaded.items.items.len);
    try std.testing.expect(reloaded.items.items[0].done);
    try std.testing.expectEqualStrings("Buy milk\t& 'eggs' \\ now", reloaded.items.items[0].text);
    try std.testing.expectEqualStrings("Read book", reloaded.items.items[1].text);
}

test "parseId and error paths" {
    const gpa = std.testing.allocator;
    try std.testing.expectEqual(@as(u64, 1), try parseId("1"));
    try std.testing.expectEqual(@as(u64, 42), try parseId("0042"));
    try std.testing.expectError(error.InvalidId, parseId(""));
    try std.testing.expectError(error.InvalidId, parseId("0"));
    try std.testing.expectError(error.InvalidId, parseId("-1"));
    try std.testing.expectError(error.InvalidId, parseId("abc"));
    try std.testing.expectError(error.InvalidId, parseId("1000000000000000000"));

    var store: Store = .{};
    defer store.deinit(gpa);
    try std.testing.expectError(error.EmptyText, store.add(gpa, "  \n "));
    try std.testing.expectError(error.NotFound, store.markDone(99));
    try std.testing.expectError(error.NotFound, store.remove(gpa, 99));
}
