const std = @import("std");

var buf: [2048]u8 = undefined;

const allocator = std.heap.page_allocator;

const Instruction = struct {
    op: enum { add, sub },
    operand: i64,
    condition: ?struct {
        op: enum { lt, gt },
        operand: i64,
    } = null,
};

const Range = struct {
    lo: i64,
    hi: i64,

    const all: Range = .{ .lo = std.math.minInt(i64), .hi = std.math.maxInt(i64) };

    fn intersect(a: Range, b: Range) ?Range {
        const lo = @max(a.lo, b.lo);
        const hi = @min(a.hi, b.hi);
        return if (lo <= hi) .{ .lo = lo, .hi = hi } else null;
    }

    fn lessThan(_: void, a: Range, b: Range) bool {
        return a.lo < b.lo;
    }

    fn size(self: Range) u64 {
        return @intCast(self.hi - self.lo + 1);
    }
};

fn parseLine(line: []const u8) !Instruction {
    var it = std.mem.tokenizeAny(u8, line, " \r");
    _ = it.next(); // acc
    _ = it.next(); // =
    const lhs = it.next().?;
    const is_add = it.next().?[0] == '+';
    const rhs = it.next().?;

    var result: Instruction = .{
        .op = if (is_add) .add else .sub,
        .operand = try std.fmt.parseInt(i64, if (is_add) rhs else lhs, 10),
    };

    if (it.next() != null) { // "if"
        _ = it.next(); // acc
        const is_less = it.next().?[0] == '<';
        result.condition = .{
            .op = if (is_less) .lt else .gt,
            .operand = try std.fmt.parseInt(i64, it.next().?, 10),
        };
    }

    return result;
}

fn parse(input: []const u8) ![]Instruction {
    var instructions: std.ArrayList(Instruction) = .empty;
    errdefer instructions.deinit(allocator);

    var lines = std.mem.tokenizeAny(u8, input, "\r\n");
    while (lines.next()) |line| {
        try instructions.append(allocator, try parseLine(line));
    }

    return instructions.toOwnedSlice(allocator);
}

fn step(acc: i64, instruction: *const Instruction) i64 {
    if (instruction.condition) |cond| {
        switch (cond.op) {
            .lt => {
                if (acc >= cond.operand) return acc;
            },
            .gt => {
                if (acc <= cond.operand) return acc;
            },
        }
    }

    switch (instruction.op) {
        .add => {
            return acc + instruction.operand;
        },
        .sub => {
            return instruction.operand - acc;
        },
    }
}

fn stepBack(instruction: *const Instruction, current: []const Range, next: *std.ArrayList(Range)) !void {
    var runs: Range = Range.all;
    var skips: ?Range = null;

    if (instruction.condition) |cond| {
        switch (cond.op) {
            .lt => {
                runs.hi = cond.operand - 1;
                skips = .{ .lo = cond.operand, .hi = Range.all.hi };
            },
            .gt => {
                runs.lo = cond.operand + 1;
                skips = .{ .lo = Range.all.lo, .hi = cond.operand };
            },
        }
    }

    const x = instruction.operand;
    for (current) |range| {
        const undone: Range = switch (instruction.op) {
            .add => .{ .lo = range.lo - x, .hi = range.hi - x },
            .sub => .{ .lo = x - range.hi, .hi = x - range.lo },
        };

        if (undone.intersect(runs)) |r| try next.append(allocator, r);

        if (skips) |s| {
            if (range.intersect(s)) |r| try next.append(allocator, r);
        }
    }
}

fn merge(ranges: *std.ArrayList(Range)) void {
    if (ranges.items.len == 0) return;

    std.mem.sort(Range, ranges.items, {}, Range.lessThan);

    var dest: usize = 0;
    for (ranges.items[1..]) |r| {
        if (r.lo == ranges.items[dest].hi + 1) {
            ranges.items[dest].hi = r.hi;
        } else {
            dest += 1;
            ranges.items[dest] = r;
        }
    }

    ranges.shrinkRetainingCapacity(dest + 1);
}

pub fn part1(input: []const u8) ![]const u8 {
    const instructions = try parse(input);
    defer allocator.free(instructions);

    var acc: i64 = 2026;
    for (instructions) |instruction| {
        acc = step(acc, &instruction);
    }

    return std.fmt.bufPrint(&buf, "{d}", .{acc}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    const instructions = try parse(input);
    defer allocator.free(instructions);

    var current: std.ArrayList(Range) = .empty;
    defer current.deinit(allocator);
    var next: std.ArrayList(Range) = .empty;
    defer next.deinit(allocator);

    try current.append(allocator, .{ .lo = 2026, .hi = 2026 });

    var i = instructions.len;
    while (i > 0) {
        i -= 1;
        next.clearRetainingCapacity();
        try stepBack(&instructions[i], current.items, &next);
        merge(&next);
        std.mem.swap(std.ArrayList(Range), &current, &next);
    }

    var count: u64 = 0;
    for (current.items) |r| {
        count += r.size();
    }

    return std.fmt.bufPrint(&buf, "{d}", .{count}) catch "error";
}
