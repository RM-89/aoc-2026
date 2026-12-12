const std = @import("std");

var buf: [2048]u8 = undefined;

const Direction = enum { N, E, S, W };

const Point = struct { x: usize = 0, y: usize = 0 };

const TraceState = enum { Loop, Damaged, Invalid };

const WalkTraceResult = struct {
    state: TraceState,
    steps: usize,
};

const RepairRegion = struct {
    cells: []Point,
    solutions: std.ArrayList([]u8) = .empty,

    pub fn deinit(self: *RepairRegion, allocator: std.mem.Allocator) void {
        allocator.free(self.cells);

        for (self.solutions.items) |solution| {
            allocator.free(solution);
        }

        self.solutions.deinit(allocator);
    }
};

const Board = struct {
    grid: [][]u8,
    damaged: usize,
    changed: bool,

    pub fn create(grid: [][]u8) Board {
        var board = Board{ .grid = grid, .damaged = 0, .changed = false };

        board.countDamagedTraces();

        return board;
    }

    pub fn countDamagedTraces(self: *Board) void {
        self.damaged = 0;
        for (0..self.grid.len) |y| {
            for (0..self.grid[y].len) |x| {
                if (self.grid[y][x] == '.') self.damaged += 1;
            }
        }
    }

    pub fn isDamaged(self: *Board) bool {
        return self.damaged > 0;
    }

    fn walk(self: *Board, start: Point) WalkTraceResult {
        const first = self.grid[start.y][start.x];
        var dir = pickInitialDirection(first) orelse return .{ .state = .Invalid, .steps = 0 };

        var x = start.x;
        var y = start.y;
        var steps: usize = 0;
        const limit = self.grid.len * self.grid[0].len * 4 + 4;

        while (true) {
            switch (dir) {
                .N => {
                    if (y == 0) return .{ .state = .Invalid, .steps = steps };
                    y -= 1;
                },
                .E => {
                    if (x + 1 >= self.grid[y].len) return .{ .state = .Invalid, .steps = steps };
                    x += 1;
                },
                .S => {
                    if (y + 1 >= self.grid.len) return .{ .state = .Invalid, .steps = steps };
                    y += 1;
                },
                .W => {
                    if (x == 0) return .{ .state = .Invalid, .steps = steps };
                    x -= 1;
                },
            }

            steps += 1;

            const c = self.grid[y][x];

            if (c == '.') return .{ .state = .Damaged, .steps = steps };
            if (c == '#') return .{ .state = .Invalid, .steps = steps };
            if (x == start.x and y == start.y) return .{ .state = .Loop, .steps = steps };

            dir = follow(c, dir) orelse return .{ .state = .Invalid, .steps = steps };

            if (steps > limit) return .{ .state = .Invalid, .steps = steps };
        }
    }

    // The board is valid if either of the following are true:
    // - It's not damaged and the traces form a single loop
    // - The trace at the given start point is not part of a loop (as long as the board is damaged, no loops should
    //   exist after any trace is altered)
    pub fn isValid(self: *Board, start: Point) bool {
        if (!self.isDamaged()) return self.isSingleLoop();
        if (self.grid[start.y][start.x] == '.') return true;

        return self.walk(start).state == .Damaged;
    }

    fn isSingleLoop(self: *Board) bool {
        var total: usize = 0;
        var start: Point = undefined;

        for (self.grid, 0..) |row, y| {
            for (row, 0..) |c, x| {
                if (c == '.' or c == '#') continue;

                if (total == 0) start = .{ .x = x, .y = y };
                total += 1;
            }
        }
        if (total == 0) return false;

        const result = self.walk(start);
        return result.state == .Loop and result.steps == total;
    }

    pub fn set(self: *Board, x: usize, y: usize, c: u8) void {
        const old = self.grid[y][x];
        if (old == c) return;

        self.grid[y][x] = c;
        self.changed = true;

        if (old == '.') self.damaged -= 1;
        if (c == '.') self.damaged += 1;
    }

    pub fn canConnect(self: *Board, x: usize, y: usize, direction: Direction, strict: bool) bool {
        const cell: u8 = switch (direction) {
            .N => if (y > 0) self.grid[y - 1][x] else return false,
            .E => if (x + 1 < self.grid[y].len) self.grid[y][x + 1] else return false,
            .S => if (y + 1 < self.grid.len) self.grid[y + 1][x] else return false,
            .W => if (x > 0) self.grid[y][x - 1] else return false,
        };

        if (cell == '.') return !strict;

        const accepts = switch (direction) {
            .N => "|F7",
            .E => "-7J",
            .S => "|LJ",
            .W => "-FL",
        };

        return std.mem.indexOfScalar(u8, accepts, cell) != null;
    }

    fn neighbour(self: *Board, x: usize, y: usize, direction: Direction) ?u8 {
        return switch (direction) {
            .N => if (y > 0) self.grid[y - 1][x] else null,
            .E => if (x + 1 < self.grid[y].len) self.grid[y][x + 1] else null,
            .S => if (y + 1 < self.grid.len) self.grid[y + 1][x] else null,
            .W => if (x > 0) self.grid[y][x - 1] else null,
        };
    }

    pub fn canPlace(self: *Board, x: usize, y: usize, trace: u8) bool {
        if (trace == '.' or trace == '#') return false;

        for ([_]Direction{ .N, .E, .S, .W }) |direction| {
            const opens_here = connects(trace, direction);
            const cell = self.neighbour(x, y, direction) orelse {
                if (opens_here) return false;
                continue;
            };

            if (cell == '.') continue;
            if (cell == '#') {
                if (opens_here) return false;
                continue;
            }

            if (opens_here != connects(cell, opposite(direction))) return false;
        }

        return true;
    }

    pub fn getPrintTime(self: *Board) usize {
        var print_time: usize = 0;
        for (0..self.grid.len) |y| {
            for (0..self.grid[y].len) |x| {
                const base: usize = switch (self.grid[y][x]) {
                    '|' => 2,
                    '-' => 3,
                    'F' => 5,
                    '7' => 7,
                    'L' => 11,
                    'J' => 13,
                    else => continue,
                };

                print_time += base * (y + 1 + (x * 1000));
            }
        }

        return print_time;
    }

    pub fn debugPrint(self: *Board, pretty: bool) void {
        for (0..self.grid.len) |y| {
            for (0..self.grid[y].len) |x| {
                const c = self.grid[y][x];
                var out: u21 = @as(u21, c);
                if (pretty) {
                    out = switch (c) {
                        '-' => '─',
                        '|' => '│',
                        'F' => '┌',
                        '7' => '┐',
                        'L' => '└',
                        'J' => '┘',
                        else => c,
                    };
                }

                std.debug.print("{u}", .{out});
            }

            std.debug.print("\n", .{});
        }

        std.debug.print("\nPrint time: {d} ms\n{d} damaged traces remain\n\n", .{ self.getPrintTime(), self.damaged });
    }
};

fn pickInitialDirection(trace: u8) ?Direction {
    return switch (trace) {
        '|' => .S,
        '-' => .E,
        'F' => .E,
        '7' => .S,
        'L' => .N,
        'J' => .W,
        else => null,
    };
}

fn follow(trace: u8, direction: Direction) ?Direction {
    return switch (trace) {
        '|' => if (direction == .N or direction == .S) direction else null,
        '-' => if (direction == .E or direction == .W) direction else null,
        'F' => switch (direction) {
            .N => .E,
            .W => .S,
            else => null,
        },
        '7' => switch (direction) {
            .N => .W,
            .E => .S,
            else => null,
        },
        'L' => switch (direction) {
            .S => .E,
            .W => .N,
            else => null,
        },
        'J' => switch (direction) {
            .S => .W,
            .E => .N,
            else => null,
        },
        else => null,
    };
}

fn opposite(direction: Direction) Direction {
    return switch (direction) {
        .N => .S,
        .E => .W,
        .S => .N,
        .W => .E,
    };
}

fn connects(trace: u8, direction: Direction) bool {
    return follow(trace, opposite(direction)) != null;
}

fn regionLessThan(_: void, a: RepairRegion, b: RepairRegion) bool {
    return a.solutions.items.len < b.solutions.items.len;
}

const BoardFixer9000 = struct {
    allocator: std.mem.Allocator,

    board: Board,

    const traces = [_]u8{ '|', '-', 'F', '7', 'L', 'J' };

    pub fn parse(allocator: std.mem.Allocator, input: []const u8) !BoardFixer9000 {
        var rows: std.ArrayList([]u8) = .empty;
        errdefer {
            for (rows.items) |row| allocator.free(row);
            rows.deinit(allocator);
        }

        var it = std.mem.splitScalar(u8, input, '\n');
        while (it.next()) |line| {
            const trimmed = std.mem.trim(u8, line, &std.ascii.whitespace);
            if (trimmed.len == 0) continue;

            const row = try allocator.dupe(u8, trimmed);
            errdefer allocator.free(row);
            try rows.append(allocator, row);
        }

        const owned_rows = try rows.toOwnedSlice(allocator);
        errdefer {
            for (owned_rows) |row| allocator.free(row);
            allocator.free(owned_rows);
        }

        const board = Board.create(owned_rows);

        return .{
            .allocator = allocator,
            .board = board,
        };
    }

    pub fn repairBasic(self: *BoardFixer9000) void {
        var steps_since_changed: usize = 0;
        const board = &self.board;
        while (true) {
            board.changed = false;

            for (0..board.grid.len) |y| {
                for (0..board.grid[y].len) |x| {
                    if (board.grid[y][x] != '.') continue;

                    const N = board.canConnect(x, y, Direction.N, steps_since_changed > 0);
                    const E = board.canConnect(x, y, Direction.E, steps_since_changed > 0);
                    const S = board.canConnect(x, y, Direction.S, steps_since_changed > 0);
                    const W = board.canConnect(x, y, Direction.W, steps_since_changed > 0);

                    if (N and !E and S and !W)
                        board.set(x, y, '|')
                    else if (!N and E and !S and W)
                        board.set(x, y, '-')
                    else if (!N and E and S and !W)
                        board.set(x, y, 'F')
                    else if (!N and !E and S and W)
                        board.set(x, y, '7')
                    else if (N and E and !S and !W)
                        board.set(x, y, 'L')
                    else if (N and !E and !S and W)
                        board.set(x, y, 'J');
                }
            }

            if (!board.changed) {
                steps_since_changed += 1;

                if (steps_since_changed == 2) break;
            } else {
                steps_since_changed = 0;
            }
        }
    }

    fn pushNeighbour(
        self: *BoardFixer9000,
        stack: *std.ArrayList(Point),
        visited: []bool,
        width: usize,
        x: usize,
        y: usize,
    ) !void {
        if (self.board.grid[y][x] != '.') return;

        const index = y * width + x;
        if (visited[index]) return;

        visited[index] = true;
        try stack.append(self.allocator, .{ .x = x, .y = y });
    }

    fn collectRepairRegions(self: *BoardFixer9000) ![]RepairRegion {
        if (self.board.grid.len == 0) return self.allocator.alloc(RepairRegion, 0);

        const height = self.board.grid.len;
        const width = self.board.grid[0].len;

        const visited = try self.allocator.alloc(bool, height * width);
        defer self.allocator.free(visited);
        @memset(visited, false);

        var regions: std.ArrayList(RepairRegion) = .empty;
        errdefer {
            for (regions.items) |*region| region.deinit(self.allocator);
            regions.deinit(self.allocator);
        }

        var stack: std.ArrayList(Point) = .empty;
        defer stack.deinit(self.allocator);

        for (0..height) |y| {
            for (0..width) |x| {
                if (self.board.grid[y][x] != '.') continue;
                if (visited[y * width + x]) continue;

                var cells: std.ArrayList(Point) = .empty;
                defer cells.deinit(self.allocator);

                visited[y * width + x] = true;
                try stack.append(self.allocator, .{ .x = x, .y = y });

                while (stack.pop()) |point| {
                    try cells.append(self.allocator, point);

                    if (point.y > 0) try self.pushNeighbour(&stack, visited, width, point.x, point.y - 1);
                    if (point.y + 1 < height) try self.pushNeighbour(&stack, visited, width, point.x, point.y + 1);
                    if (point.x > 0) try self.pushNeighbour(&stack, visited, width, point.x - 1, point.y);
                    if (point.x + 1 < width) try self.pushNeighbour(&stack, visited, width, point.x + 1, point.y);
                }

                const owned_cells = try cells.toOwnedSlice(self.allocator);
                regions.append(self.allocator, .{ .cells = owned_cells }) catch |err| {
                    self.allocator.free(owned_cells);
                    return err;
                };
            }
        }

        return try regions.toOwnedSlice(self.allocator);
    }

    fn enumerateRegion(self: *BoardFixer9000, region: *RepairRegion) !void {
        var best_index: ?usize = null;
        var best_count: usize = traces.len + 1;
        var best_traces: [traces.len]u8 = undefined;

        for (region.cells, 0..) |point, index| {
            if (self.board.grid[point.y][point.x] != '.') continue;

            var candidates: [traces.len]u8 = undefined;
            var count: usize = 0;

            for (traces) |trace| {
                if (self.board.canPlace(point.x, point.y, trace)) {
                    candidates[count] = trace;
                    count += 1;
                }
            }

            if (count == 0) return;

            if (count < best_count) {
                best_count = count;
                best_index = index;
                best_traces = candidates;

                if (count == 1) break;
            }
        }

        const index = best_index orelse {
            const saved = try self.allocator.alloc(u8, region.cells.len);
            for (region.cells, 0..) |point, i| {
                saved[i] = self.board.grid[point.y][point.x];
            }

            region.solutions.append(self.allocator, saved) catch |err| {
                self.allocator.free(saved);
                return err;
            };
            return;
        };

        const point = region.cells[index];
        for (best_traces[0..best_count]) |trace| {
            self.board.set(point.x, point.y, trace);
            if (self.board.isValid(point)) {
                try self.enumerateRegion(region);
            }
            self.board.set(point.x, point.y, '.');
        }
    }

    fn repairRegions(self: *BoardFixer9000, regions: []RepairRegion, index: usize) bool {
        if (index == regions.len) {
            return !self.board.isDamaged() and self.board.isSingleLoop();
        }

        const region = &regions[index];
        for (region.solutions.items) |solution| {
            var applied: usize = 0;
            var ok = true;

            while (applied < region.cells.len) : (applied += 1) {
                const point = region.cells[applied];
                self.board.set(point.x, point.y, solution[applied]);

                if (!self.board.isValid(point)) {
                    applied += 1;
                    ok = false;
                    break;
                }
            }

            if (ok and self.repairRegions(regions, index + 1)) return true;

            for (region.cells[0..applied]) |point| {
                self.board.set(point.x, point.y, '.');
            }
        }

        return false;
    }

    pub fn repairAdvanced(self: *BoardFixer9000) !void {
        self.repairBasic();

        const regions = try self.collectRepairRegions();
        defer {
            for (regions) |*region| region.deinit(self.allocator);
            self.allocator.free(regions);
        }

        for (regions) |*region| {
            errdefer {
                for (region.cells) |point| self.board.set(point.x, point.y, '.');
            }

            try self.enumerateRegion(region);

            for (region.cells) |point| {
                self.board.set(point.x, point.y, '.');
            }
        }

        std.mem.sort(RepairRegion, regions, {}, regionLessThan);

        std.debug.assert(self.repairRegions(regions, 0));
    }

    pub fn deinit(self: *BoardFixer9000) void {
        for (self.board.grid) |row| self.allocator.free(row);
        self.allocator.free(self.board.grid);
        self.* = undefined;
    }
};

pub fn part1(input: []const u8) ![]const u8 {
    const allocator = std.heap.page_allocator;
    var bf9k = try BoardFixer9000.parse(allocator, input);

    bf9k.repairBasic();

    return std.fmt.bufPrint(&buf, "{d}", .{bf9k.board.getPrintTime()}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    const allocator = std.heap.page_allocator;
    var bf9k = try BoardFixer9000.parse(allocator, input);

    try bf9k.repairAdvanced();

    return std.fmt.bufPrint(&buf, "{d}", .{bf9k.board.getPrintTime()}) catch "error";
}
