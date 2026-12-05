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

            while (v != 0) {
                const d: u8 = @intCast(v % 10);
                v /= 10;
                result += @as(u32, if (d == button.a) button.b else d) * place;
                place *= 10;
            }

            v = result;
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

    return v;
}

pub fn part1(input: []const u8) ![]const u8 {
    var buffer: [9]Button = undefined;
    const buttons = parse(input, &buffer);

    const allocator = std.heap.page_allocator;
    var set = std.AutoHashMap(u32, void).init(allocator);
    defer set.deinit();

    try set.ensureTotalCapacity(256);
    try set.put(0, {});

    for (1..4) |len| {
        switch (len) {
            1 => {
                for (0..buttons.len) |i| {
                    var value: u32 = 0;
                    value = pressButton(buttons[i], value);
                    try set.put(value, {});
                }
            },
            2 => {
                for (0..buttons.len) |i| {
                    for (0..buttons.len) |j| {
                        var value: u32 = 0;
                        value = pressButton(buttons[i], value);
                        value = pressButton(buttons[j], value);
                        try set.put(value, {});
                    }
                }
            },
            3 => {
                for (0..buttons.len) |i| {
                    for (0..buttons.len) |j| {
                        for (0..buttons.len) |k| {
                            var value: u32 = 0;
                            value = pressButton(buttons[i], value);
                            value = pressButton(buttons[j], value);
                            value = pressButton(buttons[k], value);
                            try set.put(value, {});
                        }
                    }
                }
            },
            else => {},
        }
    }

    var result: u32 = 0;
    var it = set.keyIterator();
    std.debug.print("{d} values\n", .{set.len});
    while (it.next()) |key_ptr| {
        result += key_ptr.*;
    }

    return std.fmt.bufPrint(&buf, "{d}", .{result}) catch "error";
}

pub fn part2(input: []const u8) ![]const u8 {
    _ = input;
    // Your solution here
    return std.fmt.bufPrint(&buf, "not implemented: {d}", .{0}) catch "error";
}
