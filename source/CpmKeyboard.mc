using Toybox.Graphics;
using Toybox.Lang;

// Up/Down selects a row, then a key. Start confirms the current selection.
class CpmKeyboard {
    private const MAX_LENGTH = 80;
    private var letters as Lang.Array<Lang.String> = ["ABCDEFG", "HIJKLMN", "OPQRSTU", "VWXYZ01", "2345678", "9.:=?*-"];
    private var lowercase as Lang.Array<Lang.String> = ["abcdefg", "hijklmn", "opqrstu", "vwxyz01", "2345678", "9.:=?*-"];
    private var punctuation as Lang.Array<Lang.String> = ["!\"#$%&'", "()+,-./", ":;<=>?@", "[\\]^_`{", "|}~*"];
    private var actions as Lang.Array<Lang.String> = ["Space", "Del", "abc", "Enter", "^Z"];
    private var layout = 0;
    private var choosingKey = false;
    private var row = 0;
    private var column = 0;
    var text as Lang.String = "";

    function initialize() {}

    function reset() {
        text = "";
        layout = 0;
        choosingKey = false;
        row = 0;
        column = 0;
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
        if (!choosingKey) {
            column = 0;
            choosingKey = true;
            return null;
        }
        choosingKey = false;
        var keys = rows();
        if (row < keys.size()) {
            append(keys[row].substring(column, column + 1) as Lang.String);
        } else {
            switch (column) {
                case 0: append(" "); break;
                case 1:
                    if (text.length() > 0) {
                        text = text.substring(0, text.length() - 1) as Lang.String;
                    }
                    break;
                case 2:
                    layout = (layout + 1) % 3;
                    row = rows().size();
                    break;
                case 3: return text + "\r";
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

    function draw(dc, actionFont) {
        var center = dc.getWidth() / 2;
        var keys = rows();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(center, 13, Graphics.FONT_XTINY, "CP/M keyboard", Graphics.TEXT_JUSTIFY_CENTER);

        var preview = text + "_";
        while (dc.getTextWidthInPixels(preview, Graphics.FONT_XTINY) > 165) {
            preview = preview.substring(1, preview.length()) as Lang.String;
        }
        dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(center, 31, Graphics.FONT_XTINY, preview, Graphics.TEXT_JUSTIFY_CENTER);

        for (var index = 0; index <= keys.size(); index += 1) {
            var isActionRow = index == keys.size();
            var count = isActionRow ? actions.size() : keys[index].length();
            var width = isActionRow ? 34 : 24;
            var left = center - (count * width) / 2;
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
                    if (key == 2 && layout == 1) { label = "Sym"; }
                    if (key == 2 && layout == 2) { label = "ABC"; }
                } else {
                    label = keys[index].substring(key, key + 1);
                }
                if (selected) {
                    dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
                    dc.fillRectangle(left + key * width, y, width, 14);
                }
                dc.setColor(selected ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.drawText(left + key * width + width / 2, y + 7, isActionRow ? actionFont : Graphics.FONT_XTINY, label,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        var hint = choosingKey ? "Start: pick key" : "Start: pick row";
        if (text.length() == MAX_LENGTH) { hint = "Input full"; }
        dc.drawText(center, 151, Graphics.FONT_XTINY, hint, Graphics.TEXT_JUSTIFY_CENTER);
    }
}
