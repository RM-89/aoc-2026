const std = @import("std");

var buf: [2048]u8 = undefined;

const Vec2 = struct {
    x: usize,
    y: usize,

    pub fn manhattanDistance(self: Vec2, other: Vec2) f64 {
        const dx = @max(self.x, other.x) - @min(self.x, other.x);
        const dy = @max(self.y, other.y) - @min(self.y, other.y);
        return @floatFromInt(dx + dy);
    }
};

const Connection = struct {
    cost: f64,
    from: Vec2,
    to: Vec2,
};

const CellRecord = struct {
    position: Vec2,
    connection: ?Connection,
    cost_so_far: f64,
    estimated_total_cost: f64,

    pub fn compare(_: void, a: CellRecord, b: CellRecord) std.math.Order {
        const by_total = std.math.order(a.estimated_total_cost, b.estimated_total_cost);
        return if (by_total != .eq) by_total else std.math.order(b.cost_so_far, a.cost_so_far);
    }
};

const Region = struct {
    map: std.ArrayList([]const u8) = .empty,
    map_size: usize = 0,
    robot_positions: std.ArrayList(Vec2) = .empty,
    goal_positions: std.ArrayList(Vec2) = .empty,

    fn addRow(self: *Region, allocator: std.mem.Allocator, line: []const u8) !void {
        const y = self.map.items.len;
        try self.map.append(allocator, line);
        self.map_size += line.len;

        for (line, 0..) |cell, x| {
            switch (cell) {
                '@' => try self.robot_positions.append(allocator, .{ .x = x, .y = y }),
                'S' => try self.goal_positions.append(allocator, .{ .x = x, .y = y }),
                else => {},
            }
        }
    }

    fn isPassable(self: *const Region, x: usize, y: usize) bool {
        if (y >= self.map.items.len or x >= self.map.items[y].len) return false;
        return switch (self.map.items[y][x]) {
            '.', 'S' => true,
            else => false,
        };
    }

    fn getConnections(self: *const Region, allocator: std.mem.Allocator, from: Vec2) ![]Connection {
        var connections: std.ArrayList(Connection) = .empty;
        errdefer connections.deinit(allocator);

        const candidates = [_]?Vec2{
            if (from.y > 0) .{ .x = from.x, .y = from.y - 1 } else null,
            .{ .x = from.x + 1, .y = from.y },
            .{ .x = from.x, .y = from.y + 1 },
            if (from.x > 0) .{ .x = from.x - 1, .y = from.y } else null,
        };

        for (candidates) |candidate| {
            const to = candidate orelse continue;
            if (!self.isPassable(to.x, to.y)) continue;
            try connections.append(allocator, .{ .cost = 1, .from = from, .to = to });
        }

        return connections.toOwnedSlice(allocator);
    }

    pub fn findPath(self: *const Region, allocator: std.mem.Allocator, robot: usize, goal: usize) !?[]Connection {
        const start_position = self.robot_positions.items[robot];
        const goal_position = self.goal_positions.items[goal];

        const start: CellRecord = .{
            .position = start_position,
            .connection = null,
            .cost_so_far = 0,
            .estimated_total_cost = start_position.manhattanDistance(goal_position),
        };

        var queue: std.PriorityQueue(CellRecord, void, CellRecord.compare) = .empty;
        defer queue.deinit(allocator);

        var open: std.AutoHashMapUnmanaged(Vec2, CellRecord) = .empty;
        defer open.deinit(allocator);

        var closed: std.AutoHashMapUnmanaged(Vec2, CellRecord) = .empty;
        defer closed.deinit(allocator);

        try queue.push(allocator, start);
        try open.put(allocator, start.position, start);

        while (queue.pop()) |current| {
            const latest = open.get(current.position) orelse continue;
            if (current.cost_so_far > latest.cost_so_far) continue;

            if (std.meta.eql(current.position, goal_position)) {
                var path: std.ArrayList(Connection) = .empty;
                errdefer path.deinit(allocator);

                var record = current;
                while (record.connection) |connection| {
                    try path.append(allocator, connection);
                    record = closed.get(connection.from) orelse open.get(connection.from).?;
                }

                std.mem.reverse(Connection, path.items);
                return try path.toOwnedSlice(allocator);
            }

            const connections = try self.getConnections(allocator, current.position);
            defer allocator.free(connections);

            for (connections) |connection| {
                const end_position = connection.to;
                const cost = current.cost_so_far + connection.cost;
                var heuristic: f64 = undefined;

                if (closed.get(end_position)) |record| {
                    if (record.cost_so_far <= cost) continue;
                    _ = closed.remove(end_position);
                    heuristic = record.estimated_total_cost - record.cost_so_far;
                } else if (open.get(end_position)) |record| {
                    if (record.cost_so_far <= cost) continue;
                    heuristic = record.estimated_total_cost - record.cost_so_far;
                } else {
                    heuristic = end_position.manhattanDistance(goal_position);
                }

                const end_record: CellRecord = .{
                    .position = end_position,
                    .connection = connection,
                    .cost_so_far = cost,
                    .estimated_total_cost = cost + heuristic,
                };
                try open.put(allocator, end_position, end_record);
                try queue.push(allocator, end_record);
            }

            _ = open.remove(current.position);
            try closed.put(allocator, current.position, current);
        }

        return null;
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

    var result: usize = 1;
    for (regions) |r| {
        var instructions: usize = 0;
        for (0..r.robot_positions.items.len) |robot| {
            for (0..r.goal_positions.items.len) |goal| {
                if (try r.findPath(allocator, robot, goal)) |path| {
                    instructions += path.len;
                }
            }
        }
        result *= instructions;
    }

    return std.fmt.bufPrint(&buf, "{d}", .{result}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    _ = input;
    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}
