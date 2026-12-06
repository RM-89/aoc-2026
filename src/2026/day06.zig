const std = @import("std");

var buf: [2048]u8 = undefined;

const Map = std.AutoHashMap(u32, std.AutoHashMap(u32, void));

// parses the input into a comprehensive map of id -> connections
fn parse(input: []const u8) !Map {
    const allocator = std.heap.page_allocator;

    var map = Map.init(allocator);

    var it = std.mem.splitScalar(u8, input, '\n');
    while (it.next()) |line| {
        if (line.len == 0) continue;

        var line_it = std.mem.splitScalar(u8, line, '-');
        const id = try std.fmt.parseInt(u32, line_it.next().?, 10);
        const connection_list = line_it.next() orelse break;

        var connections_it = std.mem.splitScalar(u8, connection_list, ',');
        while (connections_it.next()) |connection| {
            const conn = try std.fmt.parseInt(u32, std.mem.trim(u8, connection, "\t\r\n"), 10);

            const id_entry = try map.getOrPut(id);
            if (!id_entry.found_existing) {
                id_entry.value_ptr.* = std.AutoHashMap(u32, void).init(allocator);
            }
            try id_entry.value_ptr.*.put(conn, {});

            const conn_entry = try map.getOrPut(conn);
            if (!conn_entry.found_existing) {
                conn_entry.value_ptr.* = std.AutoHashMap(u32, void).init(allocator);
            }
            try conn_entry.value_ptr.*.put(id, {});
        }
    }

    return map;
}

pub fn part1(input: []const u8) ![]const u8 {
    var map = try parse(input);
    defer {
        var it = map.valueIterator();
        while (it.next()) |inner| inner.deinit();
        map.deinit();
    }

    var to_remove = try std.ArrayList(u32).initCapacity(std.heap.page_allocator, 16);
    defer to_remove.deinit(std.heap.page_allocator);

    while (map.count() > 1) {
        var it = map.iterator();
        while (it.next()) |entry| {
            if (entry.value_ptr.*.count() < 4) {
                try to_remove.append(std.heap.page_allocator, entry.key_ptr.*);
            }
        }

        for (to_remove.items) |key| {
            var clean_it = map.iterator();
            while (clean_it.next()) |other| {
                if (other.key_ptr.* != key) {
                    _ = other.value_ptr.*.remove(key);
                }
            }

            const remove_entry = try map.getOrPut(key);
            remove_entry.value_ptr.*.deinit();
            map.removeByPtr(remove_entry.key_ptr);
        }

        to_remove.clearRetainingCapacity();
    }

    var it = map.keyIterator();
    const key = (it.next() orelse return "empty").*;
    return std.fmt.bufPrint(&buf, "{d}", .{key}) catch "error";
}

const Point = struct { i32, i32 };

fn findDistance(allocator: std.mem.Allocator, connections: *const Map, from: u32, to: u32) !u32 {
    var dists = std.AutoHashMap(u32, u32).init(allocator);
    defer dists.deinit();
    try dists.put(from, 0);

    var queue: std.ArrayList(u32) = .empty;
    defer queue.deinit(allocator);
    try queue.append(allocator, from);

    var head: usize = 0;
    while (head < queue.items.len) : (head += 1) {
        const current = queue.items[head];
        if (current == to) break;

        const next_dist = dists.get(current).? + 1;
        const neighbors = connections.getPtr(current) orelse return error.UnknownLight;

        var it = neighbors.keyIterator();
        while (it.next()) |next| {
            const entry = try dists.getOrPut(next.*);
            if (!entry.found_existing) {
                entry.value_ptr.* = next_dist;
                try queue.append(allocator, next.*);
            }
        }
    }

    return dists.get(to) orelse error.NoPath;
}

fn findPointsAtDistanceOf(allocator: std.mem.Allocator, point: Point, dist: i32) ![]Point {
    const len: usize = @as(usize, @intCast(dist)) * 4;
    const list = try allocator.alloc(Point, len);

    var i: usize = 0;
    var x: i32 = -dist;
    while (x <= dist) : (x += 1) {
        const r = dist - @as(i32, @intCast(@abs(x)));

        list[i] = .{ point[0] + x, point[1] - r };
        i += 1;
        if (r != 0) {
            list[i] = .{ point[0] + x, point[1] + r };
            i += 1;
        }
    }

    return list;
}

fn intersect(allocator: std.mem.Allocator, lists: []const []const Point) ![]Point {
    if (lists.len == 0) return allocator.alloc(Point, 0);

    var counts = std.AutoHashMap(Point, usize).init(allocator);
    defer counts.deinit();

    for (lists[0]) |p| try counts.put(p, 1);

    for (lists[1..], 1..) |arr, i| {
        for (arr) |p| {
            if (counts.getPtr(p)) |count| {
                if (count.* == i) count.* = i + 1;
            }
        }
    }

    var result = std.ArrayList(Point).empty;
    errdefer result.deinit(allocator);

    var it = counts.iterator();
    while (it.next()) |kv| {
        if (kv.value_ptr.* == lists.len) try result.append(allocator, kv.key_ptr.*);
    }

    return result.toOwnedSlice(allocator);
}

pub fn part2(input: []const u8) ![]const u8 {
    const allocator = std.heap.page_allocator;

    var map = try parse(input);
    defer {
        var it = map.valueIterator();
        while (it.next()) |inner| inner.deinit();
        map.deinit();
    }

    var known: [3]Point = undefined;

    const is_example = map.count() < 10;
    if (is_example) {
        known[0] = .{ 11, 20 };
        known[1] = .{ 10, 22 };
        known[2] = .{ 12, 20 };
    } else {
        known[0] = .{ 47, 30 };
        known[1] = .{ 29, 59 };
        known[2] = .{ 56, 35 };
    }

    var candidates: [3][]Point = undefined;
    for (0..3) |i| {
        const point = known[i];
        const dist = try findDistance(allocator, &map, @intCast(i + 1), if (is_example) 7 else 2026);
        candidates[i] = try findPointsAtDistanceOf(allocator, point, @intCast(dist));
    }

    const result = try intersect(allocator, &candidates);

    return std.fmt.bufPrint(&buf, "{d},{d}", .{ result[0][0], result[0][1] }) catch "error";
}
