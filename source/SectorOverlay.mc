using Toybox.Application;
using Toybox.Lang;

class SectorOverlay {
    private const CAPACITY = 16;
    private const WORDS_PER_SECTOR = 32;
    private const STORE_KEY = "cpm-disk-v1";
    private var sectors as Lang.Array<Lang.Array<Lang.Number>> = [];

    function initialize() {
        var stored = Application.getApp().getProperty(STORE_KEY);
        if (!(stored instanceof Lang.Array) || stored.size() > CAPACITY) { return; }
        for (var slot = 0; slot < stored.size(); slot += 1) {
            var record = stored[slot];
            if (!(record instanceof Lang.Array) || record.size() != WORDS_PER_SECTOR + 1) { return; }
            for (var index = 0; index < record.size(); index += 1) {
                if (!(record[index] instanceof Lang.Number)) { return; }
            }
            if (record[0] < 52 || record[0] >= 77 * 26) { return; }
        }
        sectors = stored as Lang.Array<Lang.Array<Lang.Number>>;
    }

    function count() { return sectors.size(); }

    function find(key) {
        for (var slot = 0; slot < sectors.size(); slot += 1) {
            if (sectors[slot][0] == key) { return slot; }
        }
        return -1;
    }

    function read(key, cpu as Intel8080, address) {
        var slot = find(key);
        if (slot < 0) { return false; }
        var words = sectors[slot];
        for (var index = 1; index <= WORDS_PER_SECTOR; index += 1) {
            var packed = words[index];
            cpu.putWord(address, packed);
            cpu.putWord(address + 2, packed >> 16);
            address += 4;
        }
        return true;
    }

    function write(key, cpu as Intel8080, address) {
        if (key < 52) { return false; }
        var slot = find(key);
        if (slot < 0 && sectors.size() == CAPACITY) { return false; }

        var record = [key];
        for (var index = 0; index < WORDS_PER_SECTOR; index += 1) {
            record.add(cpu.word(address) | (cpu.word(address + 2) << 16));
            address += 4;
        }
        var updated = sectors.slice(0, sectors.size()) as Lang.Array<Lang.Array<Lang.Number>>;
        if (slot < 0) { updated.add(record); } else { updated[slot] = record; }
        // The System 1 object store writes the latest value to disk on app exit.
        try {
            Application.getApp().setProperty(STORE_KEY, updated);
        } catch (error) {
            return false;
        }
        sectors = updated;
        return true;
    }
}
