const std = @import("std");

var buf: [2048]u8 = undefined;

const max_robots = 12;

const State = [max_robots]Vec2;

const Direction = enum { N, E, S, W };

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
    from: State,
    to: State,
};

const CellRecord = struct {
    state: State,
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
            '.', '@', 'S' => true,
            else => false,
        };
    }

    fn step(self: *const Region, from: Vec2, dir: Direction) Vec2 {
        var to = from;
        switch (dir) {
            .N => to.y -|= 1,
            .E => to.x += 1,
            .S => to.y += 1,
            .W => to.x -|= 1,
        }
        return if (self.isPassable(to.x, to.y)) to else from;
    }

    fn getConnections(self: *const Region, allocator: std.mem.Allocator, from: State, count: usize) ![]Connection {
        var connections: std.ArrayList(Connection) = .empty;
        errdefer connections.deinit(allocator);

        for (std.enums.values(Direction)) |dir| {
            var to = from;
            for (to[0..count]) |*position| position.* = self.step(position.*, dir);
            if (std.meta.eql(to, from)) continue; // nobody moved
            try connections.append(allocator, .{ .cost = 1, .from = from, .to = to });
        }

        return connections.toOwnedSlice(allocator);
    }

    pub fn findPath(self: *const Region, allocator: std.mem.Allocator, starts: []const Vec2, goals: []const Vec2) !?[]Connection {
        const count = starts.len;

        var start_state: State = @splat(.{ .x = 0, .y = 0 });
        @memcpy(start_state[0..count], starts);

        const start_record: CellRecord = .{
            .state = start_state,
            .connection = null,
            .cost_so_far = 0,
            .estimated_total_cost = getHeuristicFor(start_state[0..count], goals),
        };

        var queue: std.PriorityQueue(CellRecord, void, CellRecord.compare) = .empty;
        defer queue.deinit(allocator);

        var open: std.AutoHashMapUnmanaged(State, CellRecord) = .empty;
        defer open.deinit(allocator);

        var closed: std.AutoHashMapUnmanaged(State, CellRecord) = .empty;
        defer closed.deinit(allocator);

        try queue.push(allocator, start_record);
        try open.put(allocator, start_record.state, start_record);

        while (queue.pop()) |current| {
            const latest = open.get(current.state) orelse continue;
            if (current.cost_so_far > latest.cost_so_far) continue;

            if (haveReachedGoals(current.state[0..count], goals)) {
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

            const connections = try self.getConnections(allocator, current.state, count);
            defer allocator.free(connections);

            for (connections) |connection| {
                const end_state = connection.to;
                const cost = current.cost_so_far + connection.cost;
                var heuristic: f64 = undefined;

                if (closed.get(end_state)) |record| {
                    if (record.cost_so_far <= cost) continue;
                    _ = closed.remove(end_state);
                    heuristic = record.estimated_total_cost - record.cost_so_far;
                } else if (open.get(end_state)) |record| {
                    if (record.cost_so_far <= cost) continue;
                    heuristic = record.estimated_total_cost - record.cost_so_far;
                } else {
                    heuristic = getHeuristicFor(end_state[0..count], goals);
                }

                const end_record: CellRecord = .{
                    .state = end_state,
                    .connection = connection,
                    .cost_so_far = cost,
                    .estimated_total_cost = cost + heuristic,
                };
                try open.put(allocator, end_state, end_record);
                try queue.push(allocator, end_record);
            }

            _ = open.remove(current.state);
            try closed.put(allocator, current.state, current);
        }

        return null;
    }
};

fn haveReachedGoals(robots: []const Vec2, goals: []const Vec2) bool {
    for (robots) |robot| {
        for (goals) |goal| {
            if (std.meta.eql(robot, goal)) break;
        } else return false;
    }
    return true;
}

fn getHeuristicFor(robots: []const Vec2, goals: []const Vec2) f64 {
    var furthest: f64 = 0;
    for (robots) |robot| {
        var nearest = std.math.inf(f64);
        for (goals) |goal| nearest = @min(nearest, robot.manhattanDistance(goal));
        furthest = @max(furthest, nearest);
    }
    return furthest;
}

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

fn solve(input: []const u8, broadcast: bool) ![]const u8 {
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();
    const allocator = arena.allocator();

    const regions = try parse(allocator, input);

    var result: usize = 1;
    for (regions) |r| {
        const robots = r.robot_positions.items;
        const goals = r.goal_positions.items;
        var instructions: usize = 0;

        if (broadcast) {
            const path = try r.findPath(allocator, robots, goals) orelse return error.NoSolution;
            instructions = path.len;
        } else {
            for (0..robots.len) |robot| {
                for (0..goals.len) |goal| {
                    if (try r.findPath(allocator, robots[robot..][0..1], goals[goal..][0..1])) |path| {
                        instructions += path.len;
                    }
                }
            }
        }
        result *= instructions;
    }

    return std.fmt.bufPrint(&buf, "{d}", .{result}) catch "error";
}

pub fn part1(input: []const u8) ![]const u8 {
    return solve(input, false);
}

pub fn part2(input: []const u8) ![]const u8 {
    return solve(input, true);
}
