using Toybox.Lang;
using Toybox.System;
using Toybox.WatchUi;

class CpmMachine {
    private const CCP = 0x2400;
    private const BDOS = 0x2c00;
    private const BIOS = 0x3a00;
    private const TRAPS = 0x3a40;
    private const DPH = 0x3b00;
    private const DPB = 0x3b10;
    // Top-level CCP CALL readcom in the bundled 2400h image.
    private const SHELL_READ = 0x2795;

    const SCREEN_COLUMNS = 33;
    private const SCREEN_ROWS = 14;
    private const SELF_JUMP_LIMIT = 1300;
    var screen as Lang.Array<Lang.String> = [""];
    var loading = true;
    var waiting = false;
    var shellInput = false;
    var halted = false;
    var selfLoopAddress = -1;
    private var cpu as Intel8080;
    private var overlay as SectorOverlay;
    private var image as Lang.Array<Lang.ResourceId>;
    private var imageOffset = 0;
    private var track = 0;
    private var sector = 0;
    private var dma = 0x80;
    private var selected = true;
    private var input as Lang.Array<Lang.Number>;
    private var inputOffset = 0;
    private var terminalLine = "";
    private var selfJumpCount = 0;
    private var ignoredLoopAddress = -1;
    private var clockMinute = 0;
    private var clockSecond = 0;

    function initialize() {
        cpu = new Intel8080(method(:readPort));
        overlay = new SectorOverlay();
        image = cpmImage();
        input = "DIR\r".toUtf8Array();
        installBios();
    }

    function installBios() {
        for (var call = 0; call < 17; call += 1) {
            putJump(BIOS + call * 3, TRAPS + call * 3);
        }
        cpu.putWord(DPH + 8, 0x3b80);
        cpu.putWord(DPH + 10, DPB);
        cpu.putWord(DPH + 12, 0x3c00);
        cpu.putWord(DPH + 14, 0x3c20);
        cpu.putWord(DPB, 26);
        cpu.poke(DPB + 2, 3);
        cpu.poke(DPB + 3, 7);
        cpu.putWord(DPB + 5, 247);
        cpu.putWord(DPB + 7, 63);
        cpu.poke(DPB + 9, 0xc0);
        cpu.putWord(DPB + 11, 16);
        cpu.putWord(DPB + 13, 2);
    }

    function putJump(address, target) {
        cpu.poke(address, 0xc3);
        cpu.putWord(address + 1, target);
    }

    function readPort(port as Lang.Number) as Lang.Number {
        switch (port) {
            case 0xf0:
                var now = System.getClockTime();
                clockMinute = now.min;
                clockSecond = now.sec;
                return now.hour;
            case 0xf1: return clockMinute;
            case 0xf2: return clockSecond;
        }
        return 255;
    }

    function replaceInput(text as Lang.String) {
        input = text.toUtf8Array();
        inputOffset = 0;
        waiting = false;
    }

    function interrupt() {
        input = [];
        inputOffset = 0;
        waiting = false;
        halted = false;
        cpu.halted = false;
        track = 0;
        sector = 0;
        selected = true;
        cpu.poke(4, 0);
        // Restore the BIOS table in case the interrupted program modified it.
        for (var offset = 0; offset < 8; offset += 1) { cpu.poke(DPH + offset, 0); }
        installBios();
        beginBoot();
    }

    function beginBoot() {
        loading = true;
        shellInput = false;
        imageOffset = 0;
        selfLoopAddress = -1;
        selfJumpCount = 0;
        ignoredLoopAddress = -1;
    }

    function continueLoop() {
        ignoredLoopAddress = selfLoopAddress;
        selfLoopAddress = -1;
        selfJumpCount = 0;
    }

    function runSlice() {
        if (selfLoopAddress >= 0) { return; }
        if (loading) {
            // Each item is at most 96 guest bytes. No full image is decoded at once.
            copyBase64(CCP + imageOffset * 96, WatchUi.loadResource(image[imageOffset]) as Lang.String);
            imageOffset += 1;
            if (imageOffset == image.size()) {
                loading = false;
                putJump(0, BIOS + 3);
                putJump(5, BDOS + 6);
                cpu.sp = BIOS;
                cpu.pc = CCP + 3;
                cpu.registers[1] = cpu.peek(4);
                dma = 0x80;
            }
            return;
        }
        for (var step = 0; step < 130; step += 1) {
            if (cpu.halted) { halted = true; return; }
            var vector = cpu.pc - TRAPS;
            if (vector >= 0 && vector < 51 && vector % 3 == 0) {
                if (!bios(vector / 3)) { return; }
            } else {
                var previousPc = cpu.pc;
                if (previousPc == SHELL_READ && cpu.peek(SHELL_READ) == 0xcd && cpu.word(SHELL_READ + 1) == 0x2539) {
                    shellInput = true;
                } else if (shellInput && previousPc == SHELL_READ + 3) {
                    shellInput = false;
                }
                cpu.step();
                if (cpu.pc != previousPc) {
                    selfJumpCount = 0;
                    ignoredLoopAddress = -1;
                } else if (!cpu.halted && cpu.pc != ignoredLoopAddress) {
                    selfJumpCount += 1;
                    if (selfJumpCount >= SELF_JUMP_LIMIT) {
                        selfLoopAddress = cpu.pc;
                        return;
                    }
                }
            }
        }
    }

    function bios(call) {
        switch (call) {
            case 0: case 1: beginBoot(); return false;
            case 2: cpu.registers[7] = 0; break;
            case 3:
                if (inputOffset == input.size()) {
                    waiting = true;
                    System.println("CP/M blocked for input at " + terminalLine);
                    System.println("Disk overlay sectors: " + overlay.count().toString());
                    return false;
                }
                cpu.registers[7] = input[inputOffset];
                inputOffset += 1;
                break;
            case 4: emit(cpu.registers[1] & 127); break;
            case 7: cpu.registers[7] = 26; break;
            case 8: track = 0; break;
            case 9:
                selected = cpu.registers[1] == 0;
                cpu.putPair(2, selected ? DPH : 0);
                break;
            case 10: track = cpu.pair(0); break;
            case 11: sector = cpu.pair(0); break;
            case 12: dma = cpu.pair(0); break;
            case 13:
                readSector();
                cpu.pc = cpu.pop();
                return false;
            case 14:
                writeSector();
                cpu.pc = cpu.pop();
                return false;
            case 15: cpu.registers[7] = 255; break;
            case 16: cpu.putPair(2, cpu.pair(0)); break;
        }
        cpu.pc = cpu.pop();
        return true;
    }

    function readSector() {
        if (!validSector()) { cpu.registers[7] = 1; return; }
        var diskSector = track * 26 + sector;
        if (overlay.read(diskSector, cpu, dma)) {
            if (diskSector == 67) { restoreBundledEntries(); }
            cpu.registers[7] = 0;
            return;
        }
        var resource = diskImageSector(diskSector);
        var count = resource == null ? 0 : copyBase64(dma, WatchUi.loadResource(resource) as Lang.String);
        for (var index = count; index < 128; index += 1) {
            cpu.poke(dma + index, 229);
        }
        cpu.registers[7] = 0;
    }

    function restoreBundledEntries() {
        // The final directory record has reserved slots for BASIC and TIME.
        // Fill a slot only if a previous snapshot left it empty.
        var directory = WatchUi.loadResource(Rez.Strings.GuestSector67) as Lang.String;
        if (cpu.peek(dma) == 0xe5) {
            copyBase64(dma, directory.substring(0, 43) as Lang.String);
        }
        if (cpu.peek(dma + 96) == 0xe5) {
            copyBase64(dma + 96, directory.substring(128, directory.length()) as Lang.String);
        }
    }

    function validSector() {
        return selected && track < 79 && sector < 26;
    }

    function writeSector() {
        var written = validSector() && overlay.write(track * 26 + sector, cpu, dma);
        cpu.registers[7] = written ? 0 : 1;
    }

    function copyBase64(address, text as Lang.String) {
        var bits = 0;
        var pending = 0;
        var count = 0;
        var encoded = text.toUtf8Array();
        for (var index = 0; index < encoded.size(); index += 1) {
            var ch = encoded[index];
            var digit;
            if (ch >= 97) { digit = ch - 71; }
            else if (ch >= 65) { digit = ch - 65; }
            else if (ch >= 48) { digit = ch + 4; }
            else { digit = ch == 43 ? 62 : 63; }
            pending = (pending << 6) | digit;
            bits += 6;
            if (bits >= 8) {
                bits -= 8;
                cpu.poke(address + count, (pending >> bits) & 255);
                count += 1;
            }
        }
        return count;
    }

    function advanceScreen() {
        if (screen.size() < SCREEN_ROWS) {
            screen.add("");
            return;
        }
        for (var row = 0; row < SCREEN_ROWS - 1; row += 1) { screen[row] = screen[row + 1]; }
        screen[SCREEN_ROWS - 1] = "";
    }

    function emit(value as Lang.Number) {
        if (value == 12) {
            if (terminalLine.length() > 0) { System.println(terminalLine); }
            terminalLine = "";
            screen = [""];
        } else if (value == 10) {
            if (terminalLine.length() > 0) { System.println(terminalLine); }
            terminalLine = "";
            advanceScreen();
        } else if (value >= 32 && value < 127) {
            var glyph = value.toChar().toString();
            terminalLine += glyph;
            var row = screen.size() - 1;
            if (screen[row].length() >= SCREEN_COLUMNS) { advanceScreen(); }
            screen[screen.size() - 1] += glyph;
        }
    }
}
