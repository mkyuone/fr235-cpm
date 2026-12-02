using Toybox.Graphics;
using Toybox.Lang;

// Up/Down selects a row, then a key. Start confirms the current selection.
class CpmKeyboard {
    private const MAX_LENGTH = 80;
    private var letters as Lang.Array<Lang.String> = ["ABCDEFG", "HIJKLMN", "OPQRSTU", "VWXYZ01", "2345678", "9.:=?*-"];
    private var lowercase as Lang.Array<Lang.String> = ["abcdefg", "hijklmn", "opqrstu", "vwxyz01", "2345678", "9.:=?*-"];
    private var punctuation as Lang.Array<Lang.String> = ["!\"#$%&'", "()+,-./", ":;<=>?@", "[\\]^_`{", "|}~*"];
    private var actions as Lang.Array<Lang.String> = ["Enter", "Space", "Del", "abc", "^Z"];
    private var lastColumns as Lang.Array<Lang.Number> = [0, 0, 0, 0, 0, 0];
    private var layout = 0;
    private var choosingKey = false;
    private var row = 0;
    private var column = 0;
    var text as Lang.String = "";

    function initialize() {}

    function reset(draft as Lang.String) {
        text = draft;
        layout = 0;
        choosingKey = false;
        row = 0;
        column = 0;
        for (var index = 0; index < lastColumns.size(); index += 1) { lastColumns[index] = 0; }
    }

    function rows() as Lang.Array<Lang.String> {
        if (layout == 1) { return lowercase; }
        return layout == 2 ? punctuation : letters;
    }

    function move(step) {
        var keys = rows();
        if (choosingKey) {
            var count = row < keys.size() ? keys[row].length() : actions.size();
            column = (column + count + step) % count;
        } else {
            var count = keys.size() + 1;
            row = (row + count + step) % count;
        }
    }

    function back() {
        if (!choosingKey) { return false; }
        choosingKey = false;
        return true;
    }

    function press() as Lang.String or Null {
        var keys = rows();
        if (!choosingKey) {
            column = 0;
            if (row < keys.size()) { column = lastColumns[row] % keys[row].length(); }
            choosingKey = true;
            return null;
        }
        choosingKey = false;
        if (row < keys.size()) {
            lastColumns[row] = column;
            append(keys[row].substring(column, column + 1) as Lang.String);
        } else {
            switch (column) {
                case 0: return text + "\r";
                case 1: append(" "); break;
                case 2:
                    if (text.length() > 0) {
                        text = text.substring(0, text.length() - 1) as Lang.String;
                    }
                    break;
                case 3:
                    layout = (layout + 1) % 3;
                    row = rows().size();
                    break;
                case 4:
                    var controlZ = 26;
                    return text + controlZ.toChar().toString();
            }
        }
        return null;
    }

    function append(value as Lang.String) {
        if (text.length() < MAX_LENGTH) { text += value; }
    }

    function draw(dc, terminalFont, prompt as Lang.String) {
        var center = dc.getWidth() / 2;
        var keys = rows();
        var fieldLeft = center - 79;
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(fieldLeft, 17, terminalFont, visibleTail(prompt), Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(fieldLeft - 4, 28, 167, 16);
        dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(fieldLeft, 32, terminalFont, visibleTail(text) + "_", Graphics.TEXT_JUSTIFY_LEFT);

        for (var index = 0; index <= keys.size(); index += 1) {
            var isActionRow = index == keys.size();
            var count = isActionRow ? actions.size() : keys[index].length();
            var width = isActionRow ? 34 : 24;
            var left = center - (isActionRow ? 85 : 84);
            var y = 49 + index * 14;
            if (index == row && !choosingKey) {
                dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(left, y, count * width, 14);
            }
            for (var key = 0; key < count; key += 1) {
                var selected = index == row && choosingKey && key == column;
                var label;
                if (isActionRow) {
                    label = actions[key];
                    if (key == 3 && layout == 1) { label = "Sym"; }
                    if (key == 3 && layout == 2) { label = "ABC"; }
                } else {
                    label = keys[index].substring(key, key + 1);
                }
                if (selected) {
                    dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
                    dc.fillRectangle(left + key * width, y, width, 14);
                }
                dc.setColor(selected ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.drawText(left + key * width + width / 2, y + 7, isActionRow ? terminalFont : Graphics.FONT_XTINY, label,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        var hint = choosingKey ? "Up/Dn: key    Start: select" : "Up/Dn: row    Start: select";
        if (text.length() == MAX_LENGTH) { hint = "Input full   Del or Enter"; }
        dc.drawText(center, 153, terminalFont, hint, Graphics.TEXT_JUSTIFY_CENTER);
    }

    function visibleTail(value as Lang.String) as Lang.String {
        if (value.length() <= 30) { return value; }
        return "<" + (value.substring(value.length() - 29, value.length()) as Lang.String);
    }
}
