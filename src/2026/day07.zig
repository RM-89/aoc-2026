const std = @import("std");

var buf: [2048]u8 = undefined;

// Rewritten based on https://github.com/mkern75/AdventOfCodePython/blob/main/year2026/Day07.py
// from u/_garden_gnome on reddit, because I couldn't figure out part 2

const Point = struct { x: i64, y: i64 };
const Move = struct { dx: i64, dy: i64, to: u32 };
const Pair = struct { a: u32, b: u32 };

const Graph = struct {
    alloc: std.mem.Allocator,
    ids: std.StringHashMapUnmanaged(u32) = .empty,
    names: std.ArrayList([]const u8) = .empty,
    coord: std.ArrayList(?Point) = .empty,
    moves: std.ArrayList(std.ArrayList(Move)) = .empty,
    between: std.ArrayList(std.ArrayList(Pair)) = .empty,
    end: std.ArrayList(std.ArrayList(Pair)) = .empty,

    fn nameToId(self: *Graph, name: []const u8) !u32 {
        const gop = try self.ids.getOrPut(self.alloc, name);
        if (!gop.found_existing) {
            const id: u32 = @intCast(self.names.items.len);
            gop.value_ptr.* = id;
            try self.names.append(self.alloc, name);
            try self.coord.append(self.alloc, null);
            try self.moves.append(self.alloc, .empty);
            try self.between.append(self.alloc, .empty);
            try self.end.append(self.alloc, .empty);
        }
        return gop.value_ptr.*;
    }

    fn parseLine(self: *Graph, line: []const u8) !void {
        var buf_tokens: [6][]const u8 = undefined;

        var n: usize = 0;
        var it = std.mem.tokenizeAny(u8, line, " \t");
        while (it.next()) |tok| {
            buf_tokens[n] = tok;
            n += 1;
        }

        const p = buf_tokens[0..n];

        if (std.mem.eql(u8, p[2], "at")) {
            const loc = try self.nameToId(p[0]);

            var vit = std.mem.splitScalar(u8, p[3], ',');

            const x = try std.fmt.parseInt(i64, vit.next().?, 10);
            const y = try std.fmt.parseInt(i64, vit.next().?, 10);

            self.coord.items[loc] = .{ .x = x, .y = y };
        } else if (std.mem.eql(u8, p[3], "from")) {
            var dit = std.mem.splitScalar(u8, p[2], ',');

            const dx = try std.fmt.parseInt(i64, dit.next().?, 10);
            const dy = try std.fmt.parseInt(i64, dit.next().?, 10);

            const to = try self.nameToId(p[0]);
            const from = try self.nameToId(p[4]);

            try self.moves.items[from].append(self.alloc, .{ .dx = dx, .dy = dy, .to = to });
            try self.moves.items[to].append(self.alloc, .{ .dx = -dx, .dy = -dy, .to = from });
        } else if (std.mem.eql(u8, p[2], "between")) {
            const mid = try self.nameToId(p[0]);

            const a = try self.nameToId(p[3]);
            const b = try self.nameToId(p[5]);

            try self.between.items[mid].append(self.alloc, .{ .a = a, .b = b });
            try self.between.items[mid].append(self.alloc, .{ .a = b, .b = a });

            try self.end.items[a].append(self.alloc, .{ .a = mid, .b = b });
            try self.end.items[b].append(self.alloc, .{ .a = mid, .b = a });
        }
    }

    fn solve(self: *Graph) void {
        const coord = self.coord.items;

        var progress = true;
        while (progress) {
            progress = false;

            for (self.moves.items, 0..) |edges, from| {
                const p = coord[from] orelse continue;

                for (edges.items) |e| {
                    if (coord[e.to] != null) continue;

                    coord[e.to] = .{ .x = p.x + e.dx, .y = p.y + e.dy };
                    progress = true;
                }
            }

            for (self.between.items, 0..) |pairs, mid| {
                if (coord[mid] != null) continue;

                for (pairs.items) |pr| {
                    const p1 = coord[pr.a] orelse continue;
                    const p2 = coord[pr.b] orelse continue;

                    coord[mid] = .{
                        .x = @divFloor(p1.x + p2.x, 2),
                        .y = @divFloor(p1.y + p2.y, 2),
                    };

                    progress = true;
                    break;
                }
            }

            for (self.end.items, 0..) |entries, loc| {
                if (coord[loc] != null) continue;

                for (entries.items) |en| {
                    const m = coord[en.a] orelse continue;
                    const o = coord[en.b] orelse continue;

                    coord[loc] = .{ .x = 2 * m.x - o.x, .y = 2 * m.y - o.y };
                    progress = true;
                    break;
                }
            }

            for (self.between.items, 0..) |pairs, mid_a| {
                const pa = coord[mid_a] orelse continue;

                for (pairs.items) |pr| {
                    for (self.moves.items[pr.a].items) |m1| {
                        for (self.moves.items[pr.b].items) |m2| {
                            if (m1.dx != m2.dx or m1.dy != m2.dy) continue;

                            for (self.end.items[m1.to].items) |en| {
                                if (en.b != m2.to) continue;
                                if (coord[en.a] != null) continue;

                                coord[en.a] = .{ .x = pa.x + m1.dx, .y = pa.y + m1.dy };
                                progress = true;
                            }
                        }
                    }
                }
            }

            for (self.end.items) |list| {
                for (list.items) |e1| {
                    for (list.items) |e2| {
                        if (e1.b == e2.b and e1.a != e2.a) {
                            if (coord[e1.a]) |p| {
                                if (coord[e2.a] == null) {
                                    coord[e2.a] = p;
                                    progress = true;
                                }
                            }
                        }

                        if (e1.a == e2.a and e1.b != e2.b) {
                            if (coord[e1.b]) |p| {
                                if (coord[e2.b] == null) {
                                    coord[e2.b] = p;
                                    progress = true;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    fn get(self: *Graph, name: []const u8) !Point {
        const id = self.ids.get(name) orelse return error.OhNo;
        return self.coord.items[id] orelse return error.OhNo;
    }
};

fn solve(allocator: std.mem.Allocator, input: []const u8) !Graph {
    var g: Graph = .{ .alloc = allocator };

    var it = std.mem.splitScalar(u8, input, '\n');
    while (it.next()) |line| {
        if (line.len == 0) continue;
        try g.parseLine(line);
    }

    g.solve();

    return g;
}

pub fn part1(input: []const u8) ![]const u8 {
    const allocator = std.heap.page_allocator;

    var graph = try solve(allocator, input);
    const p = try graph.get("SHOVEL");

    return std.fmt.bufPrint(&buf, "{d},{d}", .{ p.x, p.y }) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    const allocator = std.heap.page_allocator;

    var graph = try solve(allocator, input);
    const p = try graph.get("X");

    return std.fmt.bufPrint(&buf, "{d},{d}", .{ p.x, p.y }) catch "error";
}
