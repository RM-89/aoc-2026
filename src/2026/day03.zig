const std = @import("std");

var buf: [2048]u8 = undefined;

const Point = struct {
    x: u32,
    y: u32,
};

fn rotate(origin: Point, size: usize, rotations: usize) ![3]Point {
    const n: i64 = @intCast(size);
    const k = @mod(@as(i64, @intCast(rotations)), 4 * n);
    const q = @divTrunc(k, n);
    const r = @mod(k, n);

    const a: i64, const b: i64 = switch (q) {
        0 => .{ n - r, r },
        1 => .{ -r, n - r },
        2 => .{ -(n - r), -r },
        else => .{ r, -(n - r) },
    };

    const ox: i64 = origin.x;
    const oy: i64 = origin.y;

    return .{
        try toPoint(ox + a, oy + b),
        try toPoint(ox + a - b, oy + a + b),
        try toPoint(ox - b, oy + a),
    };
}

fn toPoint(x: i64, y: i64) !Point {
    return .{
        .x = std.math.cast(u32, x) orelse return error.OutOfBounds,
        .y = std.math.cast(u32, y) orelse return error.OutOfBounds,
    };
}

fn solve(input: []const u8, with_rotations: bool) !usize {
    var map: [256][]const u8 = undefined;

    var it = std.mem.splitScalar(u8, input, '\n');
    var n: usize = 0;
    while (it.next()) |row| {
        if (n == map.len) return error.TooManyLines;
        map[n] = row;
        n += 1;
    }

    var squares: usize = 0;
    for (0..n) |y| {
        for (0..map[y].len) |x| {
            if (map[y][x] != '#') continue;

            for (1..map[y].len) |size| {
                if (y + size >= n) continue;

                const max_rotations: usize = if (with_rotations) size else 1;
                for (0..max_rotations) |r| {
                    const px = std.math.cast(u32, x) orelse continue;
                    const py = std.math.cast(u32, y) orelse continue;
                    const corners = rotate(.{.x = px, .y = py}, size, r) catch continue;

                    var valid: usize = 0;
                    for (corners) |p| {
                        if (p.y >= map.len) break;
                        if (p.x >= map[p.y].len) break;
                        if (map[p.y][p.x] != '#') break;
                        valid += 1;
                    }

                    if (valid == 3) squares += 1;
                }
            }
        }
    }

    return squares;
}

pub fn part1(input: []const u8) ![]const u8 {
    const squares = try solve(input, false);
    return std.fmt.bufPrint(&buf, "{d}", .{squares}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    const squares = try solve(input, true);
    return std.fmt.bufPrint(&buf, "{d}", .{squares}) catch "error";
}
