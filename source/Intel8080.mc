using Toybox.Lang;

class Intel8080 {
    // 256-byte pages are allocated on demand. Each Number holds four guest bytes.
    private var pages as Lang.Array<Lang.Array<Lang.Number or Null> or Null>;
    private var readPort as Lang.Method;
    var registers as Lang.Array<Lang.Number> = [0, 0, 0, 0, 0, 0, 0, 0];
    var pc = 0;
    var sp = 0;
    var flags = 2;
    var halted = false;

    function initialize(portInput as Lang.Method) {
        pages = new [64];
        readPort = portInput;
    }

    function peek(address) {
        address &= 0xffff;
        if (address >= 0x4000) { return 255; }
        var words = pages[address >> 8];
        if (words == null) { return 0; }
        var packed = words[(address >> 2) & 63];
        return packed == null ? 0 : (packed >> ((address & 3) * 8)) & 255;
    }

    function poke(address, value) {
        address &= 0xffff;
        if (address >= 0x4000) { return; }
        var page = address >> 8;
        var words = pages[page];
        if (words == null) {
            if ((value & 255) == 0) { return; }
            words = new [64];
            pages[page] = words;
        }
        var index = (address >> 2) & 63;
        var shift = (address & 3) * 8;
        var packed = words[index];
        if (packed == null) { packed = 0; }
        var updated = (packed & ~(255 << shift)) | ((value & 255) << shift);
        words[index] = updated == 0 ? null : updated;
    }

    function word(address) {
        return peek(address) | (peek(address + 1) << 8);
    }

    function putWord(address, value) {
        poke(address, value);
        poke(address + 1, value >> 8);
    }

    function fetch() {
        var value = peek(pc);
        pc = (pc + 1) & 0xffff;
        return value;
    }

    function fetchWord() {
        var value = word(pc);
        pc = (pc + 2) & 0xffff;
        return value;
    }

    function push(value) {
        sp = (sp - 2) & 0xffff;
        putWord(sp, value);
    }

    function pop() {
        var value = word(sp);
        sp = (sp + 2) & 0xffff;
        return value;
    }

    function pair(index) {
        if (index == 3) { return sp; }
        return (registers[index * 2] << 8) | registers[index * 2 + 1];
    }

    function putPair(index, value) {
        if (index == 3) {
            sp = value & 0xffff;
        } else {
            registers[index * 2] = (value >> 8) & 255;
            registers[index * 2 + 1] = value & 255;
        }
    }

    function reg(index) {
        return index == 6 ? peek(pair(2)) : registers[index];
    }

    function putReg(index, value) {
        if (index == 6) { poke(pair(2), value); } else { registers[index] = value & 255; }
    }

    function szp(value) {
        var parity = value ^ (value >> 4);
        var even = (0x9669 >> (parity & 15)) & 1;
        return 2 | (value & 128) | (value == 0 ? 64 : 0) | (even << 2);
    }

    function carry(value) {
        flags = (flags & 254) | value;
    }

    function add(value, carryIn) {
        var a = registers[7];
        var result = a + value + carryIn;
        registers[7] = result & 255;
        flags = szp(result & 255) | (result > 255 ? 1 : 0)
            | ((a & 15) + (value & 15) + carryIn > 15 ? 16 : 0);
    }

    function subtract(value, borrow, compare) {
        var a = registers[7];
        var result = a - value - borrow;
        flags = szp(result & 255) | (result < 0 ? 1 : 0)
            | ((a & 15) >= (value & 15) + borrow ? 16 : 0);
        if (!compare) { registers[7] = result & 255; }
    }

    function alu(operation, value) {
        var a = registers[7];
        switch (operation) {
            case 0: add(value, 0); break;
            case 1: add(value, flags & 1); break;
            case 2: subtract(value, 0, false); break;
            case 3: subtract(value, flags & 1, false); break;
            case 4:
                registers[7] = a & value;
                flags = szp(a & value) | (((a | value) & 8) != 0 ? 16 : 0);
                break;
            case 5: registers[7] = a ^ value; flags = szp(registers[7]); break;
            case 6: registers[7] = a | value; flags = szp(registers[7]); break;
            case 7: subtract(value, 0, true); break;
        }
    }

    function condition(code) {
        var bit = code < 2 ? 64 : code < 4 ? 1 : code < 6 ? 4 : 128;
        return ((flags & bit) != 0) == ((code & 1) != 0);
    }

    function step() {
        var op = fetch();
        if (op < 0x40) {
            lowOpcode(op);
        } else if (op < 0x80) {
            if (op == 0x76) { halted = true; }
            else { putReg((op >> 3) & 7, reg(op & 7)); }
        } else if (op < 0xc0) {
            alu((op >> 3) & 7, reg(op & 7));
        } else {
            highOpcode(op);
        }
    }

    function lowOpcode(op) {
        var p = (op >> 4) & 3;
        var r = (op >> 3) & 7;
        var group = op & 7;
        var low = op & 15;
        if (group == 0) { return; }
        if (low == 1) { putPair(p, fetchWord()); return; }
        if (low == 3 || low == 11) { putPair(p, pair(p) + (low == 3 ? 1 : -1)); return; }
        if (low == 9) {
            var sum = pair(2) + pair(p);
            putPair(2, sum);
            carry(sum > 0xffff ? 1 : 0);
            return;
        }
        if (group == 4 || group == 5) {
            var old = reg(r);
            var increment = group == 4;
            var result = (old + (increment ? 1 : -1)) & 255;
            var aux = increment ? (old & 15) == 15 : (old & 15) != 0;
            flags = szp(result) | (flags & 1) | (aux ? 16 : 0);
            putReg(r, result);
            return;
        }
        if (group == 6) { putReg(r, fetch()); return; }
        var a = registers[7];
        switch (op) {
            case 0x02: case 0x12: poke(pair(p), a); break;
            case 0x0a: case 0x1a: registers[7] = peek(pair(p)); break;
            case 0x22: putWord(fetchWord(), pair(2)); break;
            case 0x2a: putPair(2, word(fetchWord())); break;
            case 0x32: poke(fetchWord(), a); break;
            case 0x3a: registers[7] = peek(fetchWord()); break;
            case 0x07: case 0x17:
                registers[7] = ((a << 1) | (op == 0x07 ? a >> 7 : flags & 1)) & 255;
                carry(a >> 7);
                break;
            case 0x0f: case 0x1f:
                registers[7] = (a >> 1) | ((op == 0x0f ? a & 1 : flags & 1) << 7);
                carry(a & 1);
                break;
            case 0x27:
                var adjustment = ((a & 15) > 9 || (flags & 16) != 0) ? 6 : 0;
                var decimalCarry = a > 0x99 || (flags & 1) != 0;
                add(adjustment + (decimalCarry ? 0x60 : 0), 0);
                carry(decimalCarry ? 1 : 0);
                break;
            case 0x2f: registers[7] = a ^ 255; break;
            case 0x37: flags |= 1; break;
            case 0x3f: flags ^= 1; break;
        }
    }

    function highOpcode(op) {
        var group = op & 7;
        var code = (op >> 3) & 7;
        var p = (op >> 4) & 3;
        var address;
        if (group == 0) { if (condition(code)) { pc = pop(); } return; }
        if (group == 2 || group == 4) {
            address = fetchWord();
            if (condition(code)) {
                if (group == 4) { push(pc); }
                pc = address;
            }
            return;
        }
        if (group == 6) { alu(code, fetch()); return; }
        if (group == 7) { push(pc); pc = code * 8; return; }
        if ((op & 0xcf) == 0xc1) {
            var value = pop();
            if (p == 3) {
                registers[7] = value >> 8;
                flags = (value & 0xd5) | 2;
            } else { putPair(p, value); }
            return;
        }
        if ((op & 0xcf) == 0xc5) {
            push(p == 3 ? (registers[7] << 8) | flags : pair(p));
            return;
        }
        switch (op) {
            case 0xc3: case 0xcb: pc = fetchWord(); break;
            case 0xc9: case 0xd9: pc = pop(); break;
            case 0xcd: case 0xdd: case 0xed: case 0xfd:
                address = fetchWord(); push(pc); pc = address; break;
            case 0xd3: fetch(); break;
            case 0xdb: registers[7] = readPort.invoke(fetch()) as Lang.Number; break;
            case 0xe3:
                var previous = word(sp);
                putWord(sp, pair(2));
                putPair(2, previous);
                break;
            case 0xe9: pc = pair(2); break;
            case 0xeb:
                var de = pair(1);
                putPair(1, pair(2));
                putPair(2, de);
                break;
            case 0xf9: sp = pair(2); break;
            // This machine has no interrupt-generating peripherals.
            case 0xf3: case 0xfb: break;
        }
    }
}
