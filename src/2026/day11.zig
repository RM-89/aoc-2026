const std = @import("std");

var buf: [2048]u8 = undefined;

const Instruction = struct {
    op: enum { add, subtract },
    operand: i64,
    condition: ?struct {
        op: enum { less, greater },
        operand: i64,
    } = null,
};

fn parseLine(line: []const u8) !Instruction {
    var it = std.mem.tokenizeAny(u8, line, " \r");
    _ = it.next(); // acc
    _ = it.next(); // =
    const lhs = it.next().?;
    const is_add = it.next().?[0] == '+';
    const rhs = it.next().?;

    var result: Instruction = .{
        .op = if (is_add) .add else .subtract,
        .operand = try std.fmt.parseInt(i64, if (is_add) rhs else lhs, 10),
    };

    if (it.next() != null) { // "if"
        _ = it.next(); // acc
        const is_less = it.next().?[0] == '<';
        result.condition = .{
            .op = if (is_less) .less else .greater,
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

const allocator = std.heap.page_allocator;

pub fn part1(input: []const u8) ![]const u8 {
    const instructions = try parse(input);
    defer allocator.free(instructions);

    for (instructions) |instruction| {
        std.debug.print("{any}\n", .{instruction});
    }

    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    _ = input;
    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}
