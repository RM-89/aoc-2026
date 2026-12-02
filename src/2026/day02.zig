const std = @import("std");

var buf: [2048]u8 = undefined;

const colors = "roygbv";

const waypoints = blk: {
    var t: [256]?u32 = @splat(null);
    for (colors, 0..) |c, i| t[c] = i;
    break :blk t;
};

const waypoints_inverse = blk: {
    var t: [colors.len]u8 = undefined;
    for (colors, 0..) |c, i| t[i] = c;
    break :blk t;
};

pub fn part1(input: []const u8) ![]const u8 {
    var wp: u32 = waypoints['r'].?;
    var distance: u32 = 0;

    for (input) |c| {
        const target: u32 = waypoints[c] orelse break;

        while (true) {
            wp += 1;
            if (wp == colors.len) wp = 0;
            distance += 1;
            if (wp == target) break;
        }
    }

    return std.fmt.bufPrint(&buf, "{d}", .{distance}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    var instructions: [256]usize = @splat(0);
    var total_instructions: usize = 0;
    for (input) |c| {
        if (waypoints[c] == null) break;
        instructions[c] += 1;
        total_instructions += 1;
    }

    const n = @as(u32, @intCast(colors.len));
    var wp: u32 = waypoints['r'].?;
    var target = wp;
    var distance: u32 = 0;
    while (total_instructions > 0) {
        if (instructions[waypoints_inverse[target]] == 0) {
            target = if (target == 0) colors.len - 1 else target - 1;
        } else {
            var step = (target + n - wp) % n;
            if (step == 0) step = n;
            distance += step;
            wp = target;
            instructions[waypoints_inverse[target]] -= 1;
            total_instructions -= 1;
        }
    }

    return std.fmt.bufPrint(&buf, "{d}", .{distance}) catch "error";
}
