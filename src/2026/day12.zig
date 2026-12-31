const std = @import("std");

var buf: [2048]u8 = undefined;

const allocator = std.heap.page_allocator;

const infinite: u64 = std.math.maxInt(u64);

const Door = enum(u2) { top, right, bottom, left };
const doors = std.enums.values(Door);
const door_count = doors.len;

const PathCosts = [door_count][door_count]u64;
const RoomPathMap = std.AutoHashMapUnmanaged(u8, PathCosts);

const Point = struct {
    x: isize,
    y: isize,
};

const SearchRecord = struct {
    state: usize,
    distance: u64,

    fn compare(_: void, a: SearchRecord, b: SearchRecord) std.math.Order {
        return std.math.order(a.distance, b.distance);
    }
};

const SearchQueue = std.PriorityQueue(SearchRecord, void, SearchRecord.compare);

const Room = struct {
    recursive: [][]const u8,
    path_costs: PathCosts,
};

const RoomMap = std.AutoHashMapUnmanaged(u8, Room);

fn getDoorPosition(grid: []const []const u8, door: Door) Point {
    const width = grid[0].len;
    const height = grid.len;

    return switch (door) {
        .top => .{ .x = @intCast(width / 2), .y = 0 },
        .right => .{ .x = @intCast(width - 1), .y = @intCast(height / 2) },
        .bottom => .{ .x = @intCast(width / 2), .y = @intCast(height - 1) },
        .left => .{ .x = 0, .y = @intCast(height / 2) },
    };
}

fn makeState(width: usize, row: usize, column: usize, door: Door) usize {
    return (row * width + column) * door_count + @as(usize, @backingInt(door));
}

fn getDoorState(grid: []const []const u8, door: Door) usize {
    const position = getDoorPosition(grid, door);
    return makeState(
        grid[0].len,
        @intCast(position.y),
        @intCast(position.x),
        door,
    );
}

fn searchRecursive(arena: std.mem.Allocator, recursive: []const []const u8, previous: *const RoomPathMap, distances: []u64, queue: *SearchQueue, starts: []const usize) !void {
    const width = recursive[0].len;

    @memset(distances, infinite);
    queue.clearRetainingCapacity();

    for (starts) |start| {
        distances[start] = 0;
        try queue.push(arena, .{ .state = start, .distance = 0 });
    }

    while (queue.pop()) |current| {
        if (current.distance != distances[current.state]) continue;

        const cell = current.state / door_count;
        const row = cell / width;
        const column = cell % width;
        const door: Door = @fromBackingInt(@intCast(current.state % door_count));
        const room_paths = previous.getPtr(recursive[row][column]).?;

        for (doors) |next_door| {
            const path_length = room_paths[@backingInt(door)][@backingInt(next_door)];
            if (path_length == infinite) continue;

            const next_state = cell * door_count + @as(usize, @backingInt(next_door));
            const next_distance = current.distance + path_length;
            if (next_distance < distances[next_state]) {
                distances[next_state] = next_distance;
                try queue.push(arena, .{ .state = next_state, .distance = next_distance });
            }
        }

        const adjacent_state: ?usize = switch (door) {
            .top => if (row > 0) makeState(width, row - 1, column, .bottom) else null,
            .right => if (column + 1 < width) makeState(width, row, column + 1, .left) else null,
            .bottom => if (row + 1 < recursive.len) makeState(width, row + 1, column, .top) else null,
            .left => if (column > 0) makeState(width, row, column - 1, .right) else null,
        };

        if (adjacent_state) |next_state| {
            const next_distance = current.distance + 1;
            if (next_distance < distances[next_state]) {
                distances[next_state] = next_distance;
                try queue.push(arena, .{ .state = next_state, .distance = next_distance });
            }
        }
    }
}

fn measurePaths(arena: std.mem.Allocator, recursive: []const []const u8, previous: *const RoomPathMap) !PathCosts {
    const distances = try arena.alloc(u64, recursive.len * recursive[0].len * door_count);
    defer arena.free(distances);

    var queue: SearchQueue = .empty;
    defer queue.deinit(arena);

    var lengths: PathCosts = @splat(@splat(infinite));

    for (doors) |a| {
        const starts = [_]usize{getDoorState(recursive, a)};
        try searchRecursive(arena, recursive, previous, distances, &queue, &starts);

        for (doors) |b| {
            lengths[@backingInt(a)][@backingInt(b)] = distances[getDoorState(recursive, b)];
        }
    }

    return lengths;
}

fn expandPaths(arena: std.mem.Allocator, rooms: *const RoomMap, previous: *const RoomPathMap) !RoomPathMap {
    var next: RoomPathMap = .empty;
    errdefer next.deinit(arena);

    var room_it = rooms.iterator();
    while (room_it.next()) |entry| {
        const lengths = try measurePaths(arena, entry.value_ptr.recursive, previous);
        try next.put(arena, entry.key_ptr.*, lengths);
    }

    return next;
}

fn solve(arena: std.mem.Allocator, rooms: *const RoomMap) !u64 {
    var paths: RoomPathMap = .empty;
    errdefer paths.deinit(arena);

    var room_it = rooms.iterator();
    while (room_it.next()) |entry| {
        try paths.put(arena, entry.key_ptr.*, entry.value_ptr.path_costs);
    }

    for (0..8) |_| {
        const next = try expandPaths(arena, rooms, &paths);
        paths = next;
    }

    const recursive = rooms.get('T').?.recursive;

    const width = recursive[0].len;

    const distances = try arena.alloc(u64, recursive.len * width * door_count);
    defer arena.free(distances);

    const starts = try arena.alloc(usize, recursive.len);
    defer arena.free(starts);
    for (starts, 0..) |*start, row| {
        start.* = makeState(width, row, 0, .left);
    }

    var queue: SearchQueue = .empty;
    defer queue.deinit(arena);
    try searchRecursive(arena, recursive, &paths, distances, &queue, starts);

    var best = infinite;
    for (0..recursive.len) |row| {
        best = @min(best, distances[makeState(width, row, width - 1, .right)]);
    }

    return best;
}

fn parseGrid(arena: std.mem.Allocator, lines: *std.mem.SplitIterator(u8, .scalar)) ![][]const u8 {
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

fn countSteps(arena: std.mem.Allocator, mundane: []const []const u8, from: Point, to: Point) !u64 {
    var distances: std.AutoHashMapUnmanaged(Point, u64) = .empty;
    defer distances.deinit(arena);

    var queue: std.ArrayList(Point) = .empty;
    defer queue.deinit(arena);

    try distances.put(arena, from, 0);
    try queue.append(arena, from);

    var head: usize = 0;
    while (head < queue.items.len) : (head += 1) {
        const current = queue.items[head];
        const current_distance = distances.get(current).?;
        if (std.meta.eql(current, to)) return current_distance;

        const neighbors = [_]Point{
            .{ .x = current.x, .y = current.y - 1 },
            .{ .x = current.x + 1, .y = current.y },
            .{ .x = current.x, .y = current.y + 1 },
            .{ .x = current.x - 1, .y = current.y },
        };

        for (neighbors) |next| {
            if (next.x < 0 or next.y < 0) continue;

            const x: usize = @intCast(next.x);
            const y: usize = @intCast(next.y);
            if (y >= mundane.len or x >= mundane[y].len) continue;
            if (mundane[y][x] != '.') continue;

            const entry = try distances.getOrPut(arena, next);
            if (entry.found_existing) continue;

            entry.value_ptr.* = current_distance + 1;
            try queue.append(arena, next);
        }
    }

    return infinite;
}

fn parse(arena: std.mem.Allocator, input: []const u8) !RoomMap {
    var map: RoomMap = .empty;

    var lines = std.mem.splitScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const header = std.mem.trim(u8, raw, "\r");
        if (header.len == 0) continue;

        const recursive = try parseGrid(arena, &lines);
        const mundane = try parseGrid(arena, &lines);

        var path_costs: PathCosts = @splat(@splat(infinite));
        for (doors, 0..) |a, i| {
            path_costs[@backingInt(a)][@backingInt(a)] = 0;

            for (doors[i + 1 ..]) |b| {
                const distance = try countSteps(
                    arena,
                    mundane,
                    getDoorPosition(mundane, a),
                    getDoorPosition(mundane, b),
                );

                path_costs[@backingInt(a)][@backingInt(b)] = distance;
                path_costs[@backingInt(b)][@backingInt(a)] = distance;
            }
        }

        try map.put(arena, header[6], .{
            .recursive = recursive,
            .path_costs = path_costs,
        });
    }

    return map;
}

pub fn part1(input: []const u8) ![]const u8 {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const rooms = try parse(arena.allocator(), input);

    const result = try solve(arena.allocator(), &rooms);
    return std.fmt.bufPrint(&buf, "{d}", .{result}) catch "error";
}

pub fn part2(_: []const u8) ![]const u8 {
    return std.fmt.bufPrint(&buf, "Nothing to do here. Supplies delivered! \\o/", .{}) catch "error";
}
