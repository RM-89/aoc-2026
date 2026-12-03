const std = @import("std");

var buf: [2048]u8 = undefined;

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
            for (1..map[y].len) |size| {
                if (y + size >= n) continue;

                const max_rotations: usize = if (with_rotations) size else 1;
                for (0..max_rotations) |r| {
                    if (x + r >= map[y].len) break;
                    if (map[y][x + r] != '#') continue;

                    if (y + r >= map.len) break;
                    if (x + size >= map[y + r].len) break;
                    if (map[y + r][x + size] != '#') continue;

                    if (y + size >= map.len) break;
                    if (x + size - r >= map[y + size].len) break;
                    if (map[y + size][x + size - r] != '#') continue;

                    if (map[y + size - r][x] != '#') continue;

                    squares += 1;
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
