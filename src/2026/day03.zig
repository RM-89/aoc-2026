const std = @import("std");

var buf: [2048]u8 = undefined;

pub fn part1(input: []const u8) ![]const u8 {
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

            for (1..map[y].len) |offset| {
                if (x + offset >= map[y].len) break;
                if (y + offset >= n) break;
                if (x >= map[y + offset].len) break;

                if (map[y][x + offset] != '#') continue;
                if (map[y + offset][x] != '#') continue;
                if (map[y + offset][x + offset] != '#') continue;

                // Passing all the above checks means this must be a square
                squares += 1;
            }
        }
    }

    return std.fmt.bufPrint(&buf, "{d}", .{squares}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    _ = input;
    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}
