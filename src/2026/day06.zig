const std = @import("std");

var buf: [2048]u8 = undefined;

// parses the input into a comprehensive map of id -> connections
fn parse(input: []const u8) !std.AutoHashMap(u32, std.AutoHashMap(u32, void)) {
    const allocator = std.heap.page_allocator;

    var map = std.AutoHashMap(u32, std.AutoHashMap(u32, void)).init(allocator);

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

pub fn part2(input: []const u8) ![]const u8 {
    _ = input;
    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}
