const std = @import("std");

var buf: [2048]u8 = undefined;

const Type = enum {
    At,
    Offset,
    Between,
};

const Point = struct {
    x: i32,
    y: i32,

    pub fn add(self: Point, other: Point) Point {
        return .{ .x = self.x + other.x, .y = self.y + other.y };
    }

    pub fn midpoint(self: Point, other: Point) Point {
        return .{
            .x = @divTrunc(self.x + other.x, 2),
            .y = @divTrunc(self.y + other.y, 2),
        };
    }
};

const Instruction = struct {
    type: Type = Type.At,
    id: []const u8 = "",
    point: Point = Point{ .x = 0, .y = 0 },
    loc_a: []const u8 = "",
    loc_b: []const u8 = "",
};

fn parse(allocator: std.mem.Allocator, input: []const u8) ![]Instruction {
    var list: std.ArrayList(Instruction) = .empty;
    errdefer list.deinit(allocator);

    var parts: std.ArrayList([]const u8) = .empty;
    defer parts.deinit(allocator);

    var it = std.mem.splitScalar(u8, input, '\n');
    while (it.next()) |line| {
        if (line.len == 0) continue;

        parts.clearRetainingCapacity();

        var line_it = std.mem.splitScalar(u8, line, ' ');
        while (line_it.next()) |part| {
            try parts.append(allocator, part);
        }

        const p = parts.items;
        var instruction = Instruction{};
        instruction.id = p[0];

        if (std.mem.eql(u8, p[2], "at")) {
            instruction.type = Type.At;

            var value_it = std.mem.splitScalar(u8, p[3], ',');
            instruction.point.x = try std.fmt.parseInt(i32, value_it.next() orelse return error.MissingValue, 10);
            instruction.point.y = try std.fmt.parseInt(i32, value_it.next() orelse return error.MissingValue, 10);
        } else if (std.mem.eql(u8, p[3], "from")) {
            instruction.type = Type.Offset;

            var value_it = std.mem.splitScalar(u8, p[2], ',');
            instruction.point.x = try std.fmt.parseInt(i32, value_it.next() orelse return error.MissingValue, 10);
            instruction.point.y = try std.fmt.parseInt(i32, value_it.next() orelse return error.MissingValue, 10);

            instruction.loc_a = p[4];
        } else {
            instruction.type = Type.Between;

            instruction.loc_a = p[3];
            instruction.loc_b = p[5];
        }

        try list.append(allocator, instruction);
    }

    return list.toOwnedSlice(allocator);
}

pub fn part1(input: []const u8) ![]const u8 {
    const allocator = std.heap.page_allocator;
    const instructions = try parse(allocator, input);

    var map = std.StringHashMap(Point).init(allocator);
    defer map.deinit();

    var progress = true;
    while (map.count() < instructions.len and progress) {
        progress = false;
        const before = map.count();
        for (0..instructions.len) |i| {
            const inst = instructions[i];
            switch (inst.type) {
                Type.At => {
                    try map.put(inst.id, inst.point);
                },
                Type.Offset => {
                    const other = map.get(inst.loc_a) orelse continue;
                    const point = inst.point.add(other);
                    try map.put(inst.id, point);
                },
                Type.Between => {
                    const a = map.get(inst.loc_a) orelse continue;
                    const b = map.get(inst.loc_b) orelse continue;
                    const point = a.midpoint(b);
                    try map.put(inst.id, point);
                },
            }
        }
        if (map.count() > before) progress = true;
    }

    const shovel = map.get("SHOVEL") orelse return error.OhNo;

    return std.fmt.bufPrint(&buf, "{d},{d}", .{ shovel.x, shovel.y }) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    _ = input;
    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}
