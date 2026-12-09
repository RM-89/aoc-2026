const std = @import("std");

var buf: [2048]u8 = undefined;

const Board = struct {
    allocator: std.mem.Allocator,
    grid: [][]u8,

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

    pub fn repair(self: *Board) void {
        while (true) {
            for (0..self.grid.len) |y| {
                for (0..self.grid[y].len) |x| {
                    if (self.grid[y][x] != '.') continue;
                    self.grid[y][x] = 'O';
                }
            }

            break;
        }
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

    board.repair();
    board.debugPrint();

    return std.fmt.bufPrint(&buf, "{d}", .{board.getPrintTime()}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    _ = input;
    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}
