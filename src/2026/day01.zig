const std = @import("std");

var buf: [2048]u8 = undefined;

const Item = struct { id: u32, count: usize };

fn sortItemsDesc(_: void, a: Item, b: Item) bool {
    return a.count > b.count;
}

fn sortItemsAsc(_: void, a: Item, b: Item) bool {
    return a.count < b.count;
}

fn countIds(input: []const u8, allocator: std.mem.Allocator) !std.ArrayList(Item) {
    var id_map = std.StringHashMap(usize).init(allocator);
    defer id_map.deinit();

    var it = std.mem.splitScalar(u8, input, '\n');
    while (it.next()) |id| {
        if (id.len == 0) continue;
        const entry = try id_map.getOrPut(id);
        if (entry.found_existing) {
            entry.value_ptr.* += 1;
        } else {
            entry.value_ptr.* = 1;
        }
    }

    var list: std.ArrayList(Item) = .empty;

    var result_it = id_map.iterator();
    while (result_it.next()) |entry| {
        const id = try std.fmt.parseInt(u32, entry.key_ptr.*, 10);
        try list.append(allocator, .{ .id = id, .count = entry.value_ptr.* });
    }

    return list;
}


pub fn part1(input: []const u8) ![]const u8 {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const allocator = arena.allocator();

    var list = try countIds(input, allocator);
    defer list.deinit(allocator);

    std.mem.sort(Item, list.items, {}, sortItemsDesc);

    const result = list.items[0].id * list.items[1].id * list.items[2].id;

    return std.fmt.bufPrint(&buf, "{d}", .{result}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const allocator = arena.allocator();

    var list = try countIds(input, allocator);
    defer list.deinit(allocator);

    std.mem.sort(Item, list.items, {}, sortItemsAsc);

    const result = list.items[0].id * list.items[1].id * list.items[2].id;

    return std.fmt.bufPrint(&buf, "{d}", .{result}) catch "error";
}
