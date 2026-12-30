const std = @import("std");

var buf: [2048]u8 = undefined;

const allocator = std.heap.page_allocator;

const Room = struct {
    recursive: [][]const u8,
    mundane: [][]const u8,
};

const RoomMap = std.AutoHashMapUnmanaged(u8, Room);
const Lines = std.mem.SplitIterator(u8, .scalar);

fn parseGrid(arena: std.mem.Allocator, lines: *Lines) ![][]const u8 {
    var rows: std.ArrayList([]const u8) = .empty;

    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, "\r");
        if (line.len > 0) {
            try rows.append(arena, line);
        } else if (rows.items.len > 0) {
            break;
        }
    }

    return rows.toOwnedSlice(arena);
}

fn parse(arena: std.mem.Allocator, input: []const u8) !RoomMap {
    var map: RoomMap = .empty;

    var lines = std.mem.splitScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const header = std.mem.trim(u8, raw, "\r");
        if (header.len == 0) continue;

        const recursive = try parseGrid(arena, &lines);
        const mundane = try parseGrid(arena, &lines);

        try map.put(arena, header[6], .{ .recursive = recursive, .mundane = mundane });
    }
    return map;
}

pub fn part1(input: []const u8) ![]const u8 {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const rooms = try parse(arena.allocator(), input);

    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{rooms.count()}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const rooms = try parse(arena.allocator(), input);

    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{rooms.count()}) catch "error";
}
