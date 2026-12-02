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
    private const MENU_CLOSED = -1;
    private const SHORTCUTS = 0;
    private const PROGRAMS = 1;
    private const SYSTEM_MENU = 2;
    private var machine as CpmMachine;
    private var runner as Timer.Timer;
    private var keyboard as CpmKeyboard;
    private var terminalFont as WatchUi.FontResource;
    private var keyboardOpen = false;
    private var warmingGuest = false;
    private var menu = MENU_CLOSED;
    private var choice = 0;
    private var menuTitles as Lang.Array<Lang.String> = ["Shortcuts", "Programs", "System"];
    private var menuItems as Lang.Array<Lang.Array<Lang.String>> = [
        ["Keyboard", "DIR", "Type file...", "Programs >", "System >"],
        ["BASIC", "ED...", "DDT"],
        ["TIME", "CLS", "HELP", "MEM", "VER"]
    ];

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
        if (keyboardOpen) {
            keyboard.move(step);
        } else if (machine.waiting && machine.shellInput) {
            if (menu == MENU_CLOSED) { menu = SHORTCUTS; }
            var count = menuItems[menu].size();
            choice = (choice + step + count) % count;
        } else { return; }
        WatchUi.requestUpdate();
    }

    function submit() {
        if (!machine.waiting) {
            if (!machine.loading) {
                runner.stop();
                machine.interrupt();
                warmingGuest = true;
                closeShortcuts();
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
        } else if (!machine.shellInput || menu == MENU_CLOSED) {
            openKeyboard();
        } else {
            selectShortcut();
        }
    }

    function selectShortcut() {
        if (menu == SHORTCUTS) {
            switch (choice) {
                case 0: openKeyboard(); break;
                case 1: sendInput("DIR\r"); break;
                case 2: openDraft("TYPE "); break;
                case 3: menu = PROGRAMS; choice = 0; break;
                case 4: menu = SYSTEM_MENU; choice = 0; break;
            }
        } else if (menu == PROGRAMS && choice == 1) {
            openDraft("ED ");
        } else {
            sendInput(menuItems[menu][choice] + "\r");
        }
        WatchUi.requestUpdate();
    }

    function closeShortcuts() {
        menu = MENU_CLOSED;
        choice = 0;
    }

    function sendInput(text as Lang.String) {
        closeShortcuts();
        machine.replaceInput(text);
        runner.start(method(:tick), 50, true);
    }

    function openKeyboard() {
        return openDraft("");
    }

    function openDraft(draft as Lang.String) {
        if (!machine.waiting || keyboardOpen) { return false; }
        keyboard.reset(draft);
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
        if (keyboardOpen) {
            if (!keyboard.back()) { keyboardOpen = false; }
        } else if (menu == SHORTCUTS) {
            closeShortcuts();
        } else if (menu != MENU_CLOSED) {
            choice = menu == PROGRAMS ? 3 : 4;
            menu = SHORTCUTS;
        } else { return false; }
        WatchUi.requestUpdate();
        return true;
    }

    function onUpdate(dc) {
        var center = dc.getWidth() / 2;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        if (keyboardOpen) {
            keyboard.draw(dc, terminalFont, machine.screen[machine.screen.size() - 1]);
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
        if (machine.waiting) {
            status = machine.shellInput ? "Start: Keyboard  Up/Dn: Menu" : "Start: Keyboard";
            if (menu != MENU_CLOSED) { status = "Start: select    Back: return"; }
        }
        dc.drawText(center, 160, terminalFont, status, Graphics.TEXT_JUSTIFY_CENTER);
        if (machine.selfLoopAddress >= 0) { drawLoopPrompt(dc); }
        if (machine.waiting && machine.shellInput && menu != MENU_CLOSED) { drawShortcuts(dc, center); }
    }

    function drawShortcuts(dc, center) {
        var items = menuItems[menu];
        var height = 22 + items.size() * 13;
        var top = (dc.getHeight() - height) / 2;
        var left = center - 69;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(left, top, 138, height);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(left, top, 137, height - 1);
        dc.drawText(center, top + 7, terminalFont, menuTitles[menu], Graphics.TEXT_JUSTIFY_CENTER);
        for (var row = 0; row < items.size(); row += 1) {
            var y = top + 20 + row * 13;
            if (row == choice) {
                dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(left + 3, y, 132, 12);
            }
            dc.setColor(row == choice ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(left + 9, y + 2, terminalFont, items[row], Graphics.TEXT_JUSTIFY_LEFT);
        }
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
