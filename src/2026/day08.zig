const std = @import("std");

var buf: [2048]u8 = undefined;
var pw_buf: [16]u8 = undefined;

const Parameters = struct {
    seed: []const u8 = "",
    start: u64 = 0,
    length: u64 = 0,
};

const PrefixSeed: []const u8 = "Seed:";
const PrefixStart: []const u8 = "Password start:";
const PrefixLength: []const u8 = "Password length:";

fn parse(input: []const u8) !Parameters {
    var params = Parameters{};

    var it = std.mem.splitAny(u8, input, "\r\n");
    while (it.next()) |line| {
        const trimmed = std.mem.trim(u8, line, " \t");
        if (std.mem.startsWith(u8, trimmed, PrefixSeed)) {
            const seed = std.mem.trim(u8, trimmed[PrefixSeed.len..], " \t");
            params.seed = seed;
        } else if (std.mem.startsWith(u8, trimmed, PrefixStart)) {
            const start = try std.fmt.parseInt(u64, std.mem.trim(u8, trimmed[PrefixStart.len..], " \t"), 10);
            params.start = start;
        } else if (std.mem.startsWith(u8, trimmed, PrefixLength)) {
            const length = try std.fmt.parseInt(u64, std.mem.trim(u8, trimmed[PrefixLength.len..], " \t"), 10);
            params.length = length;
        }
    }

    return params;
}

fn gauss(n: u64) u64 {
    return n * (n + 1) / 2;
}

fn find(seed: []const u8, index: u64) u8 {
    const len: u64 = seed.len;
    var i = index;

    while (i > len) {
        var n: u64 = 1;
        while (len + gauss(n) < i) n += 1;
        i = 2 * n + len + gauss(n - 1) - i;
    }

    return seed[i - 1];
}

fn solve(input: []const u8, offset: u64) ![]const u8 {
    const params = try parse(input);

    const length: usize = @intCast(params.length);
    for (0..length) |i| {
        pw_buf[i] = find(params.seed, params.start + offset + i);
    }

    return pw_buf[0..length];
}

pub fn part1(input: []const u8) ![]const u8 {
    const password = try solve(input, 0);
    return std.fmt.bufPrint(&buf, "{s}", .{password}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    const password = try solve(input, 100000000000000);
    return std.fmt.bufPrint(&buf, "{s}", .{password}) catch "error";
}
