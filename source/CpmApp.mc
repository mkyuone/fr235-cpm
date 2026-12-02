using Toybox.Application;
using Toybox.Graphics;
using Toybox.Lang;
using Toybox.Timer;
using Toybox.WatchUi;

class CpmApp extends Application.AppBase {
    function initialize() { AppBase.initialize(); }

    function getInitialView() {
        var view = new CpmView();
        return [view, new CpmKeys(view)];
    }
}

class CpmView extends WatchUi.View {
    private const CELL_WIDTH = 5;
    private const ROW_PITCH = 9;
    private const TERMINAL_TOP = 26;
    private var machine as CpmMachine;
    private var runner as Timer.Timer;
    private var keyboard as CpmKeyboard;
    private var terminalFont as WatchUi.FontResource;
    private var keyboardOpen = false;
    private var warmingGuest = false;
    private var choice = 0;
    private var commands as Lang.Array<Lang.String> = ["", "DIR", "HELLO", "TYPE README.TXT", "SAVE 1 COPY.COM",
        "REN CHECK.COM=COPY.COM", "CHECK", "ERA CHECK.COM", "HELP", "DDT"];
    private var commandLabels as Lang.Array<Lang.String> = ["Keyboard", "DIR", "HELLO", "Read README", "Save copy",
        "Rename copy", "Run CHECK", "Erase CHECK", "Help", "DDT"];

    function initialize() {
        View.initialize();
        machine = new CpmMachine();
        runner = new Timer.Timer();
        keyboard = new CpmKeyboard();
        terminalFont = WatchUi.loadResource(Rez.Fonts.TerminalFont) as WatchUi.FontResource;
    }

    function onShow() { runner.start(method(:tick), 50, true); }
    function onHide() { runner.stop(); }

    function tick() as Void {
        machine.runSlice();
        if (!machine.loading) { warmingGuest = false; }
        if (machine.waiting || machine.halted || machine.selfLoopAddress >= 0) { runner.stop(); }
        WatchUi.requestUpdate();
    }

    function choose(step) {
        if (machine.selfLoopAddress >= 0) { return; }
        if (keyboardOpen) {
            keyboard.move(step);
        } else {
            choice = (choice + step + commands.size()) % commands.size();
        }
        WatchUi.requestUpdate();
    }

    function submit() {
        if (!machine.waiting) {
            if (!machine.loading) {
                runner.stop();
                machine.interrupt();
                warmingGuest = true;
                choice = 0;
                runner.start(method(:tick), 50, true);
                WatchUi.requestUpdate();
            }
            return;
        }
        if (keyboardOpen) {
            var entered = keyboard.press();
            if (entered != null) {
                keyboardOpen = false;
                sendInput(entered);
            }
            WatchUi.requestUpdate();
        } else if (choice == 0) {
            openKeyboard();
        } else {
            sendInput(commands[choice] + "\r");
        }
    }

    function sendInput(text as Lang.String) {
        machine.replaceInput(text);
        runner.start(method(:tick), 50, true);
    }

    function openKeyboard() {
        if (!machine.waiting || keyboardOpen) { return false; }
        keyboard.reset();
        keyboardOpen = true;
        WatchUi.requestUpdate();
        return true;
    }

    function back() {
        if (machine.selfLoopAddress >= 0) {
            machine.continueLoop();
            runner.start(method(:tick), 50, true);
            WatchUi.requestUpdate();
            return true;
        }
        if (!keyboardOpen) { return false; }
        if (!keyboard.back()) { keyboardOpen = false; }
        WatchUi.requestUpdate();
        return true;
    }

    function onUpdate(dc) {
        var center = dc.getWidth() / 2;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        if (keyboardOpen) {
            keyboard.draw(dc, terminalFont);
            return;
        }
        var left = center - (machine.SCREEN_COLUMNS * CELL_WIDTH) / 2;
        var right = left + machine.SCREEN_COLUMNS * CELL_WIDTH - 1;
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(center, 12, terminalFont, "CP/M 2.2  /  16K", Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(left, 22, right, 22);
        dc.drawLine(left, 154, right, 154);
        dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
        for (var row = 0; row < machine.screen.size(); row += 1) {
            dc.drawText(left, TERMINAL_TOP + row * ROW_PITCH, terminalFont, machine.screen[row], Graphics.TEXT_JUSTIFY_LEFT);
        }
        if (machine.waiting) {
            var last = machine.screen.size() - 1;
            var column = machine.screen[last].length();
            if (column < machine.SCREEN_COLUMNS) {
                dc.fillRectangle(left + column * CELL_WIDTH, TERMINAL_TOP + last * ROW_PITCH + 7, CELL_WIDTH - 1, 1);
            }
        }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        var status = "Running | Start: stop";
        if (machine.loading) { status = warmingGuest ? "Warm booting CP/M" : "Loading system"; }
        if (machine.halted) { status = "Halted | Start: reboot"; }
        if (machine.selfLoopAddress >= 0) { status = "Guest paused"; }
        if (machine.waiting) { status = "Start: " + commandLabels[choice]; }
        dc.drawText(center, 160, terminalFont, status, Graphics.TEXT_JUSTIFY_CENTER);
        if (machine.selfLoopAddress >= 0) { drawLoopPrompt(dc); }
    }

    function drawLoopPrompt(dc) {
        var center = dc.getWidth() / 2;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(center - 79, 52, 158, 76);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(center - 79, 52, 157, 75);
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.drawText(center, 62, terminalFont, "Guest loop detected", Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(center, 77, terminalFont, "PC stuck at " + machine.selfLoopAddress.format("%04X"), Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(center, 96, terminalFont, "Start: warm boot", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(center, 111, terminalFont, "Back: keep running", Graphics.TEXT_JUSTIFY_CENTER);
    }
}

class CpmKeys extends WatchUi.BehaviorDelegate {
    private var view as CpmView;

    function initialize(screen as CpmView) { BehaviorDelegate.initialize(); view = screen; }
    function onNextPage() { view.choose(1); return true; }
    function onPreviousPage() { view.choose(-1); return true; }
    function onSelect() { view.submit(); return true; }
    function onMenu() { return view.openKeyboard(); }
    function onBack() { return view.back(); }
}
