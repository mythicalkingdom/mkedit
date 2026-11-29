# mkeditg - the GUI editor

The graphical version of mkedit: the same editing core (QEdit's keys, blocks, kill buffer, macros, windows, undo/redo,
build/grep/tags, the sliding 64K buffer for files of any size), drawn with BGRABitmap / BGRAControls on Lazarus (LCL)
in the style of mkbible: a flat menu bar, a tab for every open file, the editor with line numbers, scroll bars and
light and dark themes.

![mkeditg, light theme, with a selection made by the mouse](../docs/mkeditg.png)

![mkeditg, dark theme, with the Edit menu](../docs/mkeditg-dark.png)

![mkeditg after Compile: the build log in a second window, the cursor on the first error](../docs/mkeditg-build.png)

Build (Lazarus 4 and its LCL for GTK2 are needed; GTK3 / Qt6 only need a different `--ws`):

    git clone https://github.com/bgrabitmap/bgrabitmap ~/lazarus-packages/bgrabitmap
    git clone https://github.com/bgrabitmap/bgracontrols ~/lazarus-packages/bgracontrols
    lazbuild --add-package-link ~/lazarus-packages/bgrabitmap/bgrabitmap/bgrabitmappack.lpk
    lazbuild --add-package-link ~/lazarus-packages/bgracontrols/bgracontrols.lpk
    make gui          # build/mkeditg
    make install      # also installs it (with its menu entry and icons) when it has been built

## Using it

* **Menus:** the QEdit menus (File, Block, Edit, Search, Window, Options, Macro, Print, Tools, Quit) plus View and Help. Click
  them, or press Esc and use the arrow keys, Enter and the item letters, or Alt+F / Alt+P / Alt+Q for File / Print /
  Quit. Each item shows its key. **F1** lists every command with all its keys, with a search box.
* **Tabs:** every open file has one; a click switches, × or a middle click closes (asking about unsaved changes), + opens a
  file. QEdit's windows are panes inside the editor: Ctrl+O H (or Ctrl+K O) splits, Ctrl+O N next pane, and so on.
* **Mouse:** click to place the cursor, drag to select, double click a word, triple click a line, Shift+click to extend,
  Alt+drag a column block, the wheel scrolls (Ctrl+wheel changes the text size), the scroll bar works on files of any
  size (its position is estimated until the end of the file has been read), middle click pastes the X selection,
  right click a small menu.
* **Selections:** Shift with the arrow keys, Home, End, PgUp, PgDn selects; typing replaces the selection, Backspace
  and Delete remove it. Copy, Cut and Paste use the system clipboard (and the scrap buffer as in QEdit).
* **Keys:** QEdit's, as in the terminal editor. `gui.keymap = cua` (or View, Keys) puts the usual desktop shortcuts on
  top of them: Ctrl+C / X / V / Z / Y / A / S / O / W / F / H / G. See `mkedit.cfg` for the list and for rebinding any key.
* **Find and replace** are one dialog (ignore case, whole words, backward, replace all without asking); replacing with
  questions asks Yes / No / Only this one / All / Stop in a small dialog.
* **Files:** Open uses the system file dialog; wildcards are not needed. Recently open files come back at the next
  start (`gui.session = off` stops that).
* **F9** opens a terminal window (`$TERMINAL`, else x-terminal-emulator, gnome-terminal, konsole ...); **Alt+F9** runs a
  command and shows its output in a log window; **Compile** (F10) and **Grep** (Shift+F10) fill the log and jump to the
  errors (Alt+= and Alt+- go to the next and previous one).
* **Settings** are kept in `~/.config/mkedit/mkedit.cfg` (`%APPDATA%\mkedit` on Windows), the file the terminal editor
  uses, under `gui.*` (theme, font, size, line numbers, key map, colors, window size, session). View, Editor font...
  and View, Colors... change them; every color of both themes can be set.

Options for trying it out and for the tests: `--dark`, `--light`, `--size WxH`, `--keys "C-k s ..."` (feed keys),
`--mouse "p:3:4 d:5:0"` (press / drag / select word / select line), `--answer TEXT` (a canned reply to the next
dialog), `--menu N`, `--dialog find|replace|font|colors|keys|about|ask`, `--screenshot FILE.png`, `--dump FILE.txt`
(the state of the editor), `--wait SECONDS`, `--save-settings`.

HiDPI: every size is scaled by the screen's dpi / 96. Text is one cell per character, so fixed width fonts only; wide
(CJK) characters are shown in one cell.

Windows: nothing in the GUI is Unix specific and the editor core has Windows branches (`src/uSys.pas`, the config in
`%APPDATA%\mkedit`); build with `build.bat` (or `lazbuild --ws=win32 gui\mkeditg.lpi`), installer in `installer\`.
**That build has not been tried.** The terminal editor, mkedit, is Unix only.

## Tests

`tests/gui_tests.py` (`make test-gui`) starts the program on a nested X server (Xephyr) and checks its state after
scripted keys, mouse events and dialog answers, plus a few tests with real key events sent through XTEST (python-xlib).
The editing core is the same one the terminal editor's 150-odd pseudo-terminal tests cover.
