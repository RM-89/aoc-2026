const std = @import("std");

var buf: [2048]u8 = undefined;

const Parameters = struct {
    seed: []const u8 = "",
    start: u32 = 0,
    length: u32 = 0,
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
            const start = try std.fmt.parseInt(u32, std.mem.trim(u8, trimmed[PrefixStart.len..], " \t"), 10);
            params.start = start;
        } else if (std.mem.startsWith(u8, trimmed, PrefixLength)) {
            const length = try std.fmt.parseInt(u32, std.mem.trim(u8, trimmed[PrefixLength.len..], " \t"), 10);
            params.length = length;
        }
    }

    return params;
}

pub fn part1(input: []const u8) ![]const u8 {
    const params = try parse(input);
    std.debug.print("{any}\n", .{params});

    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    _ = input;
    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}
