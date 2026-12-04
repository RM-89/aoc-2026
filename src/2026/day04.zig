const std = @import("std");

var buf: [2048]u8 = undefined;

fn repeats(code: []const u8, candidate: usize) bool {
    for (0..candidate) |i| {
        var letter: u8 = '?';
        var j = i;
        while (j < code.len) : (j += candidate) {
            if (code[j] == '?') continue;
            if (letter == '?') letter = code[j];
            if (code[j] != letter) return false;
        }
    }

    return true;
}

fn solve(code: []const u8) usize {
    for (1..code.len + 1) |i| {
        if (repeats(code, i)) return i;
    }

    return 0;
}

pub fn part1(input: []const u8) ![]const u8 {
    var shortest: usize = 0;
    var it = std.mem.splitScalar(u8, input, '\n');
    while (it.next()) |line| {
        const code = std.mem.trim(u8, line, "\t\r\n");
        shortest += solve(code);
    }

    return std.fmt.bufPrint(&buf, "{d}", .{shortest}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    var code: [20000]u8 = undefined;
    var code_len: usize = 0;

    var it = std.mem.splitScalar(u8, input, '\n');
    while (it.next()) |line| {
        const part = std.mem.trim(u8, line, "\t\r\n");
        @memcpy(code[code_len..][0..part.len], part);
        code_len += part.len;
    }

    const shortest = solve(code[0..code_len]);
    return std.fmt.bufPrint(&buf, "{d}", .{shortest}) catch "error";
}
