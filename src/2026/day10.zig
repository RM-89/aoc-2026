const std = @import("std");

var buf: [2048]u8 = undefined;

const Vec2 = struct {
    x: usize,
    y: usize,
};

const Region = struct {
    map: std.ArrayList([]const u8) = .empty,
    robot_positions: std.ArrayList(Vec2) = .empty,
    goal_positions: std.ArrayList(Vec2) = .empty,

    fn addRow(self: *Region, allocator: std.mem.Allocator, line: []const u8) !void {
        const y = self.map.items.len;
        try self.map.append(allocator, line);

        for (line, 0..) |cell, x| {
            switch (cell) {
                '@' => try self.robot_positions.append(allocator, .{ .x = x, .y = y }),
                'S' => try self.goal_positions.append(allocator, .{ .x = x, .y = y }),
                else => {},
            }
        }
    }
};

fn parse(allocator: std.mem.Allocator, input: []const u8) ![]Region {
    var regions: std.ArrayList(Region) = .empty;
    var current: Region = .{};

    var it = std.mem.splitScalar(u8, input, '\n');
    while (it.next()) |line| {
        const trimmed = std.mem.trim(u8, line, " \t\r");

        if (trimmed.len == 0) {
            if (current.map.items.len > 0) {
                try regions.append(allocator, current);
                current = .{};
            }
            continue;
        }

        try current.addRow(allocator, trimmed);
    }

    if (current.map.items.len > 0) try regions.append(allocator, current); // last region
    return regions.toOwnedSlice(allocator);
}

pub fn part1(input: []const u8) ![]const u8 {
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();
    const allocator = arena.allocator();

    const regions = try parse(allocator, input);

    for (regions) |r| {
        std.debug.print(
            "robots: {any}, goals: {any}\n",
            .{ r.robot_positions.items, r.goal_positions.items },
        );
    }

    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    _ = input;
    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}
