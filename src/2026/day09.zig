const std = @import("std");

var buf: [2048]u8 = undefined;

const Direction = enum { N, E, S, W };

const Board = struct {
    allocator: std.mem.Allocator,
    grid: [][]u8,
    changed: bool = false,

    pub fn parse(allocator: std.mem.Allocator, input: []const u8) !Board {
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

        return .{
            .allocator = allocator,
            .grid = try rows.toOwnedSlice(allocator),
        };
    }

    fn canConnect(self: *Board, x: usize, y: usize, direction: Direction, strict: bool) bool {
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

    fn set(self: *Board, x: usize, y: usize, c: u8) void {
        self.grid[y][x] = c;
        self.changed = true;
    }

    pub fn repairBasic(self: *Board) void {
        var steps_since_changed: usize = 0;
        while (true) {
            self.changed = false;

            for (0..self.grid.len) |y| {
                for (0..self.grid[y].len) |x| {
                    if (self.grid[y][x] != '.') continue;

                    const N = self.canConnect(x, y, Direction.N, steps_since_changed > 0);
                    const E = self.canConnect(x, y, Direction.E, steps_since_changed > 0);
                    const S = self.canConnect(x, y, Direction.S, steps_since_changed > 0);
                    const W = self.canConnect(x, y, Direction.W, steps_since_changed > 0);

                    if (N and !E and S and !W)
                        self.set(x, y, '|')
                    else if (!N and E and !S and W)
                        self.set(x, y, '-')
                    else if (!N and E and S and !W)
                        self.set(x, y, 'F')
                    else if (!N and !E and S and W)
                        self.set(x, y, '7')
                    else if (N and E and !S and !W)
                        self.set(x, y, 'L')
                    else if (N and !E and !S and W)
                        self.set(x, y, 'J');
                }
            }

            if (!self.changed) {
                steps_since_changed += 1;

                if (steps_since_changed == 2) break;
            } else {
                steps_since_changed = 0;
            }
        }
    }

    pub fn repairAdvanced(self: *Board) void {
        _ = self;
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

    pub fn debugPrint(self: *Board) void {
        for (0..self.grid.len) |y| {
            for (0..self.grid[y].len) |x| {
                std.debug.print("{c}", .{self.grid[y][x]});
            }

            std.debug.print("\n", .{});
        }

        std.debug.print("\nPrint time: {d} ms\n", .{self.getPrintTime()});
    }

    pub fn deinit(self: *Board) void {
        for (self.grid) |row| self.allocator.free(row);
        self.allocator.free(self.grid);
        self.* = undefined;
    }
};

pub fn part1(input: []const u8) ![]const u8 {
    const allocator = std.heap.page_allocator;
    var board = try Board.parse(allocator, input);

    board.repairBasic();
    board.debugPrint();

    return std.fmt.bufPrint(&buf, "{d}", .{board.getPrintTime()}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    const allocator = std.heap.page_allocator;
    var board = try Board.parse(allocator, input);

    board.repairBasic();
    board.repairAdvanced();
    board.debugPrint();

    return std.fmt.bufPrint(&buf, "{d}", .{board.getPrintTime()}) catch "error";
}
