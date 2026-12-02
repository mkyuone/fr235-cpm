# CP/M on the Garmin Forerunner 235

This Connect IQ watch app runs original Digital Research CP/M 2.2 CCP and BDOS code on an Intel 8080 interpreter written in Monkey C. The guest has 16 KiB of addressable RAM from `0000h` to `3FFFh`. The interpreter allocates guest RAM in 256-byte pages as needed, packs four guest bytes into each Monkey C number, and runs short timer slices to stay inside the watch's execution budget.

## Use the console

The terminal shows 33 columns by 14 rows in a left-aligned, fixed-width bitmap font. Output wraps at the right edge, and older lines scroll off the top as new lines arrive. A small underline marks where CP/M is waiting for input. The font is the public-domain Fixed 5×8 from [X.Org font-misc-misc 1.1.3](https://xorg.freedesktop.org/archive/individual/font/font-misc-misc-1.1.3.tar.xz), subset to printable ASCII.

On launch, the app lists the current `A:` files with `DIR` and waits at `A>`. Press **Start** to open the keyboard. At the CP/M command prompt, **Up/Down** opens and browses the shortcut menu. **Start** selects an item and **Back** returns one level or closes the menu.

The main menu contains **Keyboard**, **DIR**, **Type file…**, **Programs**, and **System**. **Type file…** opens a draft with `TYPE ` filled in. **Programs** contains **BASIC**, **ED…** (a draft with `ED ` filled in), and **DDT**. **System** contains **TIME**, **CLS**, **HELP**, **MEM**, and **VER**. Inside a guest program or at a CP/M confirmation prompt, **Start** opens the keyboard directly.

The keyboard shows the current guest prompt above the draft. The draft scrolls horizontally as you type, up to 80 characters. Use **Up/Down** to highlight a row and **Start** to select it. Use **Up/Down** again to highlight a key, then press **Start** to type it. Each character row remembers the last key you typed there during the draft.

The bottom row opens on **Enter** and also offers **Space**, **Del**, **abc/Sym/ABC**, and **^Z**. The layout key cycles between lowercase, punctuation, and uppercase. **Enter** sends the draft as a line. **^Z** sends the draft followed by Ctrl+Z. **Back** returns from key selection to row selection, cancels the draft from row selection, or exits the app from the console.

## Console utilities

Enter these commands at `A>` on drive `A:`. The **System** menu provides shortcuts for common utilities.

| Command | What it does |
| --- | --- |
| `CLS` | Clears the guest terminal. |
| `MEM` | Shows the 16 KiB guest address range, program load address, and live BDOS entry address. |
| `ECHO HELLO` | Prints `HELLO`. The CP/M command processor supplies the text in uppercase. |
| `VER` | Reads and displays the version reported by BDOS. |
| `TIME` | Shows the watch's current local time as `HH:MM:SS` in 24-hour format. |
| `REBOOT` | Calls CP/M's warm-boot vector and keeps completed RAM-disk writes. |
| `HELP` | Lists the common commands. |

## Tiny BASIC

Run `BASIC` at `A>` to start Sherry Brothers Tiny BASIC 3.1, a CP/M port of Li-Chen Wang's Palo Alto Tiny BASIC. Open the watch keyboard at the `>` prompt and send each line with **Enter**.

```basic
10 FOR A=1 TO 3
20 PRINT A*A
30 NEXT A
40 STOP
RUN
```

This prints `1`, `4`, and `9`. Use `LIST` to see the program, `SAVE DEMO` to store it as `DEMO.TBI`, `NEW` to clear the in-memory program, and `LOAD DEMO` to reopen it. `BYE` returns to CP/M. The `.TBI` file uses Tiny BASIC's own format and counts toward the virtual disk's 2 KiB budget for changes. [Original TINIDISK source archive](https://www.nicholson.com/rhn/files/tinybasic.tar.Z)

## Edit a text file with ED

1. At `A>`, enter `ED NOTE.TXT`. ED opens the file or creates it if needed.
2. At ED's `*` prompt, enter lowercase `i`. Type your text and use **Enter** at the end of each line.
3. Open the keyboard with an empty draft and select **^Z** to return to `*`. Enter `E` to save and exit.
4. Back at `A>`, use `TYPE NOTE.TXT` to read the file. To edit it again, open it in ED, use `#A` to load the existing text, and use `B` to move to the start of the buffer.

Lowercase `i` preserves the case of the inserted text. After saving with `E`, wait for `A>` before leaving the app with **Back**. Edited files and ED's `.BAK` backups are stored in the app's virtual disk. [Digital Research ED manual](https://www.cpm.z80.de/manuals/archive/cpm22htm/ch2.htm)

## Debug a program with DDT

Drive `A:` includes Digital Research's `DDT.COM` version 2.2. From `A>`, select **DDT** in **Programs** to start the debugger. To start it with the demo program loaded, type `DDT HELLO.COM`. At the `-` prompt, press **Start** and enter `L100,108` to disassemble the demo, `T1` to step one instruction, or `G0` to return to CP/M. See the [Digital Research CP/M manual](https://www.bitsavers.org/pdf/morrow/programs/Digital_Research_CPM_2.2_Manual_Morrow_1978.pdf#page=137) for the other commands.

If the guest repeatedly executes an instruction that jumps to itself, the emulator pauses it and opens a dialog. Press **Start** to warm-boot to `A>`, or **Back** to keep running. Keeping the loop running dismisses the dialog until execution leaves that address. The footer still offers a manual **Stop** or **Reboot** for other loops and halts. The dialog and footer carry emulator status separately from guest terminal output. A warm boot retains completed RAM-disk writes. When testing a loop in DDT, use `T1` to step through it and stay in the debugger.

## Persistent disk

The guest BIOS retains up to 16 changed 128-byte sectors, for 2 KiB of raw disk changes including directory entries and ED backups. Rewriting a changed sector reuses its slot. If all slots are in use, a write to a new sector returns a disk error to CP/M.

CP/M warm boots preserve the changes. On normal app exit, the FR235's Connect IQ 1.x object store saves the current disk overlay and restores it the next time you launch the app. Files live inside the app's virtual `A:` drive. [Garmin's Object Store documentation](https://developer.garmin.com/connect-iq/core-topics/persisting-data/)

`TIME.COM` reads the watch clock through emulator I/O ports `F0h`–`F2h`. Reading `F0h` samples hours, minutes, and seconds together. `TIME.COM` and `BASIC.COM` occupy reserved entries in the last directory record and use added blocks so earlier disk snapshots keep their file locations. If an older virtual disk already uses a reserved directory entry, its file takes precedence.

`boot-transcript.txt` contains the simulator console output. The build targets the Forerunner 235 and was tested using Garmin's default FR235 simulator profile, which reports Connect IQ 1.4.4. A physical watch test is pending.

## Simulate or sideload

Use the current Garmin SDK and its `fr235` profile. From the source directory in PowerShell 7, run the following command. Pass `-DeveloperKey` and `-Java` if the adjacent workspace does not already provide those settings.

```powershell
.\Build.ps1 -Simulate
```

The ZIP includes a signed `CPM235.PRG`. To sideload it with a USB data cable, copy it to `GARMIN/APPS/CPM235.PRG` on the watch and safely eject the drive. This uses the standard [Garmin sideload workflow](https://developer.garmin.com/connect-iq/connect-iq-basics/your-first-app/).

## Reproduce the guest image

`resources/strings/guest-image.xml` holds the 8080 system and disk sectors. The watch loads one chunk or sector at a time. To rebuild the resources and `source/GeneratedSystem.mc`, assemble the original CCP at `2400h` and BDOS at `2C00h` with `tools/asm80.py`. The `system` directory contains each utility's assembly and `.COM` binary. To rebuild a utility, use the same assembler, for example `python path/to/tools/asm80.py system/cls.asm -o system/CLS.COM`. Then run `python generate_system.py ccp.bin bdos.bin system source/GeneratedSystem.mc resources/strings/guest-image.xml`. The assembler, `orig/cpm2-plm/DDT.COM`, and `orig/cpm2-plm/ED1.COM` (bundled as `ED.COM`) come from [CP-M-C commit `005fd006`](https://github.com/teverett/CP-M-C/tree/005fd0068fe6334a80fec4a93abd0f27e0a20552). The CP/M permission notice is in `LICENSE-CPM.txt`.
