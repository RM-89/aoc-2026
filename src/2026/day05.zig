const std = @import("std");

var buf: [2048]u8 = undefined;

const Op = enum {
    Append,
    Multiply,
    Divide,
    Replace,
    Octal,
    Backspace,
};

const Button = struct {
    op: Op,
    a: u8,
    b: u8,
};

fn parse(input: []const u8, buffer: *[9]Button) []Button {
    var button = Button{ .op = Op.Append, .a = 0, .b = 0 };
    var in_brackets: bool = false;
    var assigned_a: bool = false;
    var n: usize = 0;
    var i: usize = 0;
    while (i < input.len) : (i += 1) {
        const c = input[i];
        if (std.ascii.isWhitespace(c)) continue;
        if (in_brackets) {
            if (c == 'o') {
                button.op = Op.Octal;
            } else if (c == 'b') {
                button.op = Op.Backspace;
            } else if (c == '-') {
                button.op = Op.Replace;
            } else if (c == '*') {
                button.op = Op.Multiply;
            } else if (c == '/') {
                button.op = Op.Divide;
            } else if (std.ascii.isDigit(c)) {
                if (assigned_a) {
                    button.b = c - '0';
                } else {
                    button.a = c - '0';
                    assigned_a = true;
                }
            } else if (c == ']') {
                in_brackets = false;
                assigned_a = false;

                buffer[n] = button;
                n += 1;
                button = Button{ .op = Op.Append, .a = 0, .b = 0 };
            }
        } else if (c == '[') {
            in_brackets = true;
        }
    }

    return buffer[0..n];
}

fn countDigits(value: u32) u32 {
    if (value == 0) return 1;
    return std.math.log10_int(value) + 1;
}

fn pressButton(button: Button, value: u32) u32 {
    var v = value;

    switch (button.op) {
        Op.Append => {
            v *= 10;
            v += button.a;
        },
        Op.Multiply => {
            v *= button.a;
        },
        Op.Divide => {
            v /= button.a;
        },
        Op.Replace => {
            var result: u32 = 0;
            var place: u32 = 1;

            if (v == 0 and button.a == 0) {
                v = button.b;
            } else {
                while (v != 0) {
                    const d: u8 = @intCast(v % 10);
                    v /= 10;
                    result += @as(u32, if (d == button.a) button.b else d) * place;
                    place *= 10;
                }

                v = result;
            }
        },
        Op.Octal => {
            var result: u32 = 0;
            var place: u32 = 1;

            while (v != 0) {
                result += @as(u32, v & 7) * place;
                place *= 10;
                v >>= 3;
            }

            v = result;
        },
        Op.Backspace => {
            v /= 10;
        },
    }

    return if (countDigits(v) > 4) value else v;
}

fn solve(input: []const u8, max_presses: usize) !u32 {
    var buffer: [9]Button = undefined;
    const buttons = parse(input, &buffer);

    const allocator = std.heap.page_allocator;
    var all = std.AutoHashMap(u32, void).init(allocator);
    defer all.deinit();

    try all.ensureTotalCapacity(1024);
    try all.put(0, {});

    // frontier contains the values reachable at the current depth
    var frontier = try std.ArrayList(u32).initCapacity(allocator, 16);
    defer frontier.deinit(allocator);
    try frontier.append(allocator, 0);

    for (1..max_presses + 1) |_| {
        var next_frontier = try std.ArrayList(u32).initCapacity(allocator, 16);

        for (frontier.items) |value| {
            for (buttons) |btn| {
                const new_value = pressButton(btn, value);
                if (all.get(new_value)) |_| {
                    continue;
                }
                try all.put(new_value, {});
                try next_frontier.append(allocator, new_value);
            }
        }

        frontier.deinit(allocator);
        frontier = next_frontier;

        if (frontier.items.len == 0) break;
    }

    var result: u32 = 0;
    var it = all.keyIterator();
    while (it.next()) |key_ptr| result += key_ptr.*;

    return result;
}

pub fn part1(input: []const u8) ![]const u8 {
    return std.fmt.bufPrint(&buf, "{d}", .{try solve(input, 3)}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    return std.fmt.bufPrint(&buf, "{d}", .{try solve(input, 99)}) catch "error";
}
