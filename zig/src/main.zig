//! CLI entrypoint dispatching all 5 exercises under a uniform contract.
const std = @import("std");
const Io = std.Io;
const efp = @import("efp");

pub fn main(init: std.process.Init) !u8 {
    const gpa = init.gpa;
    const arena = init.arena.allocator();
    const io = init.io;
    const args = try init.minimal.args.toSlice(arena);

    var stdout_buf: [4096]u8 = undefined;
    var stdout_fw: Io.File.Writer = .initStreaming(.stdout(), io, &stdout_buf);
    const stdout_w = &stdout_fw.interface;

    var stderr_buf: [4096]u8 = undefined;
    var stderr_fw: Io.File.Writer = .initStreaming(.stderr(), io, &stderr_buf);
    const stderr_w = &stderr_fw.interface;

    const exit_code = dispatch(gpa, io, args[1..], stdout_w, stderr_w);
    stdout_w.flush() catch {};
    stderr_w.flush() catch {};
    return exit_code;
}

fn dispatch(
    gpa: std.mem.Allocator,
    io: Io,
    args: []const [:0]const u8,
    stdout_w: *Io.Writer,
    stderr_w: *Io.Writer,
) u8 {
    if (args.len == 0) {
        stderr_w.writeAll("Error: expected exercise name (01-io, 02-validate-input, 03-calculator, 04-files, 05-todo)\n") catch {};
        return 1;
    }

    const cmd = args[0];
    const rest = args[1..];

    if (std.mem.eql(u8, cmd, "01-io")) return runIo(gpa, io, rest, stdout_w, stderr_w);
    if (std.mem.eql(u8, cmd, "02-validate-input")) return runValidate(rest, stdout_w, stderr_w);
    if (std.mem.eql(u8, cmd, "03-calculator")) return runCalc(rest, stdout_w, stderr_w);
    if (std.mem.eql(u8, cmd, "04-files")) return runFiles(gpa, io, rest, stdout_w, stderr_w);
    if (std.mem.eql(u8, cmd, "05-todo")) return runTodo(gpa, io, rest, stdout_w, stderr_w);

    stderr_w.print("Error: unknown exercise: {s}\n", .{cmd}) catch {};
    return 1;
}

fn runIo(
    gpa: std.mem.Allocator,
    io: Io,
    args: []const [:0]const u8,
    stdout_w: *Io.Writer,
    stderr_w: *Io.Writer,
) u8 {
    if (args.len > 1) {
        stderr_w.writeAll("Error: expected at most 1 argument\n") catch {};
        return 1;
    }

    var owned_stdin: ?[]u8 = null;
    defer if (owned_stdin) |buf| gpa.free(buf);

    const input: []const u8 = if (args.len == 1) args[0] else blk: {
        var stdin_buf: [4096]u8 = undefined;
        var stdin_fr: Io.File.Reader = .initStreaming(.stdin(), io, &stdin_buf);
        const bytes = stdin_fr.interface.allocRemaining(gpa, .limited(16 * 1024 * 1024)) catch {
            stderr_w.writeAll("Error: failed to read stdin\n") catch {};
            return 1;
        };
        owned_stdin = bytes;
        break :blk bytes;
    };

    const summary = efp.io.analyze(input) catch |err| switch (err) {
        error.EmptyInput => {
            stderr_w.writeAll("Error: input must not be empty\n") catch {};
            return 1;
        },
    };

    efp.io.writeSummary(stdout_w, summary) catch {
        stderr_w.writeAll("Error: failed to write output\n") catch {};
        return 1;
    };
    return 0;
}

fn runValidate(
    args: []const [:0]const u8,
    stdout_w: *Io.Writer,
    stderr_w: *Io.Writer,
) u8 {
    if (args.len != 4) {
        stderr_w.writeAll("Error: expected 4 arguments: <first_name> <last_name> <zip_code> <employee_id>\n") catch {};
        return 1;
    }

    const res = efp.validate.validateEmployee(args[0], args[1], args[2], args[3]);
    if (res.isValid()) {
        stdout_w.writeAll("OK\n") catch return 1;
        return 0;
    }
    for (res.errors()) |msg| {
        stderr_w.print("{s}\n", .{msg}) catch {};
    }
    return 1;
}

fn runCalc(
    args: []const [:0]const u8,
    stdout_w: *Io.Writer,
    stderr_w: *Io.Writer,
) u8 {
    if (args.len != 1) {
        stderr_w.writeAll("Error: expected 1 argument: <expression>\n") catch {};
        return 1;
    }

    var buf: [512]u8 = undefined;
    const formatted = efp.calc.evaluateFormatted(&buf, args[0]) catch |err| {
        const msg: []const u8 = switch (err) {
            error.EmptyExpression => "Error: empty expression\n",
            error.DivisionByZero => "Error: division by zero\n",
            error.NumericOverflow => "Error: numeric overflow\n",
            else => "Error: invalid expression\n",
        };
        stderr_w.writeAll(msg) catch {};
        return 1;
    };

    stdout_w.print("{s}\n", .{formatted}) catch return 1;
    return 0;
}

fn runFiles(
    gpa: std.mem.Allocator,
    io: Io,
    args: []const [:0]const u8,
    stdout_w: *Io.Writer,
    stderr_w: *Io.Writer,
) u8 {
    if (args.len != 1) {
        stderr_w.writeAll("Error: expected 1 argument: <file_path>\n") catch {};
        return 1;
    }

    const counts = efp.files.countFile(gpa, io, args[0]) catch {
        stderr_w.print("Error: cannot read file: {s}\n", .{args[0]}) catch {};
        return 1;
    };
    defer efp.files.deinitWordCounts(gpa, counts);

    efp.files.writeCounts(stdout_w, counts) catch return 1;
    return 0;
}

fn runTodo(
    gpa: std.mem.Allocator,
    io: Io,
    args: []const [:0]const u8,
    stdout_w: *Io.Writer,
    stderr_w: *Io.Writer,
) u8 {
    if (args.len < 3 or !std.mem.eql(u8, args[0], "--store")) {
        stderr_w.writeAll("Error: usage: 05-todo --store <path> <add|list|done|rm> [arg]\n") catch {};
        return 1;
    }

    const store_path = args[1];
    const cmd = args[2];
    const cmd_args = args[3..];

    var store = efp.todo.loadFile(gpa, io, store_path) catch {
        stderr_w.print("Error: cannot access store: {s}\n", .{store_path}) catch {};
        return 1;
    };
    defer store.deinit(gpa);

    if (std.mem.eql(u8, cmd, "list")) {
        if (cmd_args.len != 0) {
            stderr_w.writeAll("Error: list takes no additional arguments\n") catch {};
            return 1;
        }
        store.writeList(stdout_w) catch return 1;
        return 0;
    }

    if (std.mem.eql(u8, cmd, "add")) {
        if (cmd_args.len != 1) {
            stderr_w.writeAll("Error: add requires exactly 1 argument\n") catch {};
            return 1;
        }
        const item = store.add(gpa, cmd_args[0]) catch |err| switch (err) {
            error.EmptyText => {
                stderr_w.writeAll("Error: todo text must not be empty\n") catch {};
                return 1;
            },
            else => {
                stderr_w.writeAll("Error: failed to add todo\n") catch {};
                return 1;
            },
        };
        efp.todo.saveFile(gpa, io, store_path, &store) catch {
            stderr_w.print("Error: cannot access store: {s}\n", .{store_path}) catch {};
            return 1;
        };
        stdout_w.print("Added #{d}: {s}\n", .{ item.id, item.text }) catch return 1;
        return 0;
    }

    if (std.mem.eql(u8, cmd, "done") or std.mem.eql(u8, cmd, "rm")) {
        const is_done = std.mem.eql(u8, cmd, "done");
        if (cmd_args.len != 1) {
            stderr_w.print("Error: {s} requires exactly 1 argument\n", .{cmd}) catch {};
            return 1;
        }
        const id = efp.todo.parseId(cmd_args[0]) catch {
            stderr_w.print("Error: invalid todo id: {s}\n", .{cmd_args[0]}) catch {};
            return 1;
        };

        const op_res = if (is_done) store.markDone(id) else store.remove(gpa, id);
        op_res catch |err| switch (err) {
            error.NotFound => {
                stderr_w.print("Error: todo #{d} not found\n", .{id}) catch {};
                return 1;
            },
            else => return 1,
        };

        efp.todo.saveFile(gpa, io, store_path, &store) catch {
            stderr_w.print("Error: cannot access store: {s}\n", .{store_path}) catch {};
            return 1;
        };
        if (is_done) {
            stdout_w.print("Completed #{d}\n", .{id}) catch return 1;
        } else {
            stdout_w.print("Removed #{d}\n", .{id}) catch return 1;
        }
        return 0;
    }

    stderr_w.print("Error: unknown todo command: {s}\n", .{cmd}) catch {};
    return 1;
}
