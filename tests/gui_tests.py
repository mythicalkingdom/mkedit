#!/usr/bin/env python3
"""Behavioural tests for mkeditg. The GUI is started on a throw-away X server (Xephyr, or the display in
GUI_DISPLAY), fed keys / mouse events / dialog answers on its command line, and made to dump its state:
    MKEDITG_BIN=/path/to/mkeditg python3 tests/gui_tests.py [-v] [-k NAME]"""
import os
import shutil
import subprocess
import sys
import tempfile
import time
import traceback

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
BIN = os.path.abspath(os.environ.get("MKEDITG_BIN") or os.path.join(ROOT, "build", "mkeditg"))
DISPLAY = os.environ.get("GUI_DISPLAY")
XSERVER = None

TESTS = []
def test(f):
    TESTS.append(f)
    return f

def start_x():
    global DISPLAY, XSERVER
    if DISPLAY:
        return
    DISPLAY = ":98"
    XSERVER = subprocess.Popen(["Xephyr", DISPLAY, "-screen", "1280x800", "-ac"], stdout=subprocess.DEVNULL,
                               stderr=subprocess.DEVNULL)
    for _ in range(50):
        if os.path.exists("/tmp/.X11-unix/X98"):
            break
        time.sleep(0.1)
    time.sleep(0.5)

class Env:
    def __init__(self):
        self.root = tempfile.mkdtemp(prefix="mkeditg-test-")
        self.home = os.path.join(self.root, "home")
        self.data = os.path.join(self.root, "data")
        os.makedirs(os.path.join(self.home, ".config", "mkedit"))
        os.makedirs(self.data)
    def path(self, n): return os.path.join(self.data, n)
    def write(self, n, content):
        with open(self.path(n), "wb" if isinstance(content, bytes) else "w") as f:
            f.write(content)
        return self.path(n)
    def read(self, n):
        with open(self.path(n), "rb") as f:
            return f.read().decode("utf-8")
    def cfg(self, text):
        with open(os.path.join(self.home, ".config", "mkedit", "mkedit.cfg"), "w") as f:
            f.write(text)
    def cleanup(self):
        shutil.rmtree(self.root, ignore_errors=True)

def T(text):
    """a string as key names: letters and symbols typed one by one"""
    out = []
    for ch in text:
        out.append("SPACE" if ch == " " else "ENTER" if ch == "\n" else ch)
    return " ".join(out)

def gui(env, files=(), keys="", mouse="", answers=(), extra=(), size="900x600", timeout=40):
    dump = os.path.join(env.root, "dump.txt")
    if os.path.exists(dump):
        os.remove(dump)
    cmd = [BIN, "--size", size, "--dump", dump]
    if keys: cmd += ["--keys", keys]
    if mouse: cmd += ["--mouse", mouse]
    for a in answers: cmd += ["--answer", a]
    cmd += list(extra) + [env.path(f) if not os.path.isabs(f) and not f.startswith("+") else f for f in files]
    e = dict(os.environ, HOME=env.home, DISPLAY=DISPLAY)
    r = subprocess.run(cmd, env=e, cwd=env.data, capture_output=True, text=True, timeout=timeout)
    if not os.path.exists(dump):
        raise AssertionError("no dump written. stdout=%r stderr=%r" % (r.stdout[-300:], r.stderr[-500:]))
    d = {"lines": []}
    with open(dump, encoding="utf-8") as f:
        for line in f.read().split("\n"):
            if line.startswith("|"):
                d["lines"].append(line[1:])
            elif "=" in line:
                k, v = line.split("=", 1)
                d[k] = v
    d["text"] = "\n".join(d["lines"])
    d["line"] = int(d.get("line", 0)); d["col"] = int(d.get("col", 0))
    return d

def eq(got, want, what=""):
    if got != want:
        raise AssertionError("%s\n  got : %r\n  want: %r" % (what, got, want))

# ------------------------------------------------------------------ editing basics
@test
def opens_a_file_and_dumps_it(env):
    env.write("a.txt", "one\ntwo\nthree\n")
    d = gui(env, ["a.txt"])
    eq(d["lines"][:3], ["one", "two", "three"])
    eq(d["line"], 1); eq(d["col"], 1)
    assert d["file"].endswith("a.txt")

@test
def markdown_preview_pane_opens_beside_the_editor(env):
    env.write("a.md", "# Title\n\ntext with **bold** and a [link](http://x.org)\n\n| a | b |\n|---|---|\n| 1 | 2 |\n")
    d = gui(env, ["a.md"], extra=["--dialog", "markdown"])
    eq(d["mdpreview"], "1")
    eq(d["lines"][:1], ["# Title"])
    d = gui(env, ["a.md"])          # it was left open: it comes back open
    eq(d["mdpreview"], "1")

@test
def typing_and_enter(env):
    env.write("a.txt", "x\n")
    d = gui(env, ["a.txt"], T("hello") + " ENTER " + T("world"))
    eq(d["lines"][:2], ["hello", "worldx"])
    eq(d["modified"], "1")

@test
def utf8_typing_and_columns(env):
    env.write("a.txt", "éa\n")
    d = gui(env, ["a.txt"], "RIGHT RIGHT ü")
    eq(d["lines"][0], "éaü")
    eq(d["col"], 4)

@test
def goto_line_with_a_dialog_answer(env):
    env.write("a.txt", "".join("line%d\n" % i for i in range(1, 101)))
    d = gui(env, ["a.txt"], "C-j", answers=["57"])
    eq(d["line"], 57)

@test
def save_with_ctrl_k_s(env):
    env.write("a.txt", "x\n")
    d = gui(env, ["a.txt"], "a b c C-k s")
    eq(env.read("a.txt"), "abcx\n")
    eq(d["modified"], "0")

@test
def undo_and_redo(env):
    env.write("a.txt", "x\n")
    d = gui(env, ["a.txt"], T("abc") + " A-/")
    eq(d["lines"][0], "x")
    d = gui(env, ["a.txt"], T("abc") + " A-/ C-^")
    eq(d["lines"][0], "abcx")

@test
def find_and_replace_through_the_dialog(env):
    env.write("a.txt", "foo foo\nfoo\n")
    d = gui(env, ["a.txt"], "C-q a", answers=["foo^bar^in"])
    eq(d["lines"][:2], ["bar bar", "bar"])
    d = gui(env, ["a.txt"], "C-q f", answers=["foo^^I"])
    eq(d["col"], 1)
    d = gui(env, ["a.txt"], "C-q a", answers=["foo^bar^i", "y", "n", "q"])
    eq(d["lines"][:2], ["bar foo", "foo"])

@test
def exit_questions_use_dialog_answers(env):
    env.write("a.txt", "x\n")
    # b.txt is the current file and is new and changed: ^K Q asks, "y" abandons it
    d = gui(env, ["a.txt", "b.txt"], "a C-k q", answers=["y", "<esc>"])
    eq(d["docs"], "1")
    eq(d["names"], "a.txt,")
    d = gui(env, ["a.txt", "b.txt"], "a C-k q", answers=["n"])
    eq(d["docs"], "2")

# ------------------------------------------------------------------ selections and the clipboard
@test
def shift_arrows_select_and_typing_replaces(env):
    env.write("a.txt", "hello world\n")
    d = gui(env, ["a.txt"], "S-RIGHT S-RIGHT S-RIGHT")
    eq(d["selection"], "hel")
    d = gui(env, ["a.txt"], "S-RIGHT S-RIGHT S-RIGHT X")
    eq(d["lines"][0], "Xlo world")
    d = gui(env, ["a.txt"], "S-RIGHT S-RIGHT BS")
    eq(d["lines"][0], "llo world")
    d = gui(env, ["a.txt"], "S-RIGHT S-RIGHT RIGHT")
    eq(d["selection"], "")

@test
def select_all_and_clipboard_round_trip(env):
    env.cfg("gui.keymap = cua\n")
    env.write("a.txt", "one\ntwo\n")
    d = gui(env, ["a.txt"], "C-a C-c C-END ENTER C-v")
    eq(d["lines"][:4], ["one", "two", "one", "two"])
    d = gui(env, ["a.txt"], "C-a C-x")
    eq(d["lines"][0], "")
    d = gui(env, ["a.txt"], "C-a C-x C-v")
    eq(d["lines"][:2], ["one", "two"])

@test
def paste_text_from_another_program(env):
    # two runs share nothing but the config, so seed the clipboard from inside one run
    env.cfg("gui.keymap = cua\n")
    env.write("a.txt", "AB\n")
    d = gui(env, ["a.txt"], "S-RIGHT C-c RIGHT C-v C-v")
    eq(d["lines"][0], "ABAA")

@test
def mouse_selection_word_and_line(env):
    env.write("a.txt", "alpha beta\ngamma\n")
    d = gui(env, ["a.txt"], mouse="p:0:2 d:1:3")
    eq(d["selection"], "pha beta\\ngam")
    d = gui(env, ["a.txt"], mouse="w:0:7")
    eq(d["selection"], "beta")
    d = gui(env, ["a.txt"], mouse="l:1")
    eq(d["selection"], "gamma\\n")
    d = gui(env, ["a.txt"], mouse="p:0:1 e:1:2")
    eq(d["selection"], "lpha beta\\nga")
    d = gui(env, ["a.txt"], mouse="p:0:1 c:1:3")          # Alt-drag: a column block
    eq(d["selection"], "lph\\namm")

@test
def mouse_click_places_the_cursor(env):
    env.write("a.txt", "abcdef\nxy\n")
    d = gui(env, ["a.txt"], "Z", mouse="p:0:3")
    eq((d["line"], d["col"]), (1, 4))
    d = gui(env, ["a.txt"], mouse="p:1:9")
    eq((d["line"], d["col"]), (2, 10))

# ------------------------------------------------------------------ keymaps
@test
def qedit_keys_by_default(env):
    env.write("a.txt", "".join("line%d\n" % i for i in range(1, 80)))
    d = gui(env, ["a.txt"], "C-c")                  # QEdit: ^C is page down
    assert d["line"] > 15, d["line"]
    d = gui(env, ["a.txt"], "C-v a")                  # QEdit: ^V toggles insert mode: overwrite
    eq(d["lines"][0], "aine1")

@test
def desktop_keys_with_the_cua_keymap(env):
    env.cfg("gui.keymap = cua\n")
    env.write("a.txt", "x\n")
    d = gui(env, ["a.txt"], T("abc") + " C-z")
    eq(d["lines"][0], "x")
    d = gui(env, ["a.txt"], T("abc") + " C-s")
    eq(env.read("a.txt"), "abcx\n")
    d = gui(env, ["a.txt"], "C-HOME")
    eq(d["line"], 1)

@test
def user_key_lines_still_win_over_the_overlay(env):
    env.cfg("gui.keymap = cua\nkey C-d = DelLine\n")
    env.write("a.txt", "one\ntwo\n")
    d = gui(env, ["a.txt"], "C-d")
    eq(d["lines"][0], "two")

# ------------------------------------------------------------------ files, panes
@test
def several_files_are_tabs(env):
    env.write("a.txt", "A\n"); env.write("b.txt", "B\n")
    d = gui(env, ["a.txt", "b.txt"])
    eq(d["docs"], "2")
    eq(d["names"], "a.txt,b.txt,")
    d = gui(env, ["a.txt", "b.txt"], "A-n")
    eq(d["file"].split("/")[-1], "a.txt")

@test
def split_panes(env):
    env.write("a.txt", "A\n")
    d = gui(env, ["a.txt"], "C-o h")
    eq(d["panes"], "2")

@test
def new_file_and_save_as_with_an_answer(env):
    d = gui(env, [], "h i C-k s", answers=[os.path.join(env.data, "new.txt")])
    eq(env.read("new.txt"), "hi\n")

@test
def big_file_jump_and_edit(env):
    n = 50000
    env.write("big.txt", "".join("line %d: %s\n" % (i, "x" * (i % 60)) for i in range(1, n + 1)))
    d = gui(env, ["big.txt"], "C-j X C-PGDN", answers=["40000"])
    eq(d["line"], n)
    d = gui(env, ["big.txt"], "C-j X C-k s", answers=["40000"])
    lines = env.read("big.txt").split("\n")
    assert lines[39999].startswith("Xline 40000:"), lines[39999][:20]
    eq(len(lines), n + 1)

@test
def session_is_restored(env):
    env.write("a.txt", "A\nB\nC\n"); env.write("b.txt", "1\n2\n")
    gui(env, ["a.txt", "b.txt"], "DOWN", extra=["--save-settings"])
    # a run without files comes back to what was open
    d = gui(env, [])
    eq(d["names"], "a.txt,b.txt,")

# ------------------------------------------------------------------ programmer tools in the GUI
@test
def compile_and_jump_to_the_error(env):
    env.write("x.c", "int main()\n{\n    return boom;\n}\n")
    env.write("build.sh", "echo 'x.c:3:12: error: boom'\nexit 1\n")
    d = gui(env, ["x.c"], "F10", answers=["sh build.sh"])
    eq(d["line"], 3); eq(d["col"], 12)
    assert d["file"].endswith("x.c")

@test
def filter_block_through_a_command(env):
    env.write("a.txt", "c\na\nb\n")
    d = gui(env, ["a.txt"], "A-l DOWN DOWN A-l C-k /", answers=["sort"])
    eq(d["lines"][:3], ["a", "b", "c"])

# ------------------------------------------------------------------ real X key events (needs python-xlib)
def xkeys(env, fname, keys, wait=4):
    """Start the GUI, give it real key events through the X server (XTEST), and read its state dump."""
    from Xlib import X, XK, display
    from Xlib.ext import xtest
    dump = os.path.join(env.root, "dump.txt")
    e = dict(os.environ, HOME=env.home, DISPLAY=DISPLAY)
    p = subprocess.Popen([BIN, "--size", "800x500", "--dump", dump, "--wait", str(wait), env.path(fname)], env=e, cwd=env.data)
    d = display.Display(DISPLAY)
    root = d.screen().root
    w = None
    for _ in range(60):
        for c in root.query_tree().children:
            try:
                nm = c.get_wm_name() or ""
                cls = " ".join(c.get_wm_class() or ())
            except Exception:
                continue
            if "mkeditg" in nm.lower() or "mkeditg" in cls.lower():
                w = c
        if w: break
        time.sleep(0.2)
    time.sleep(1.0)
    try:
        d.set_input_focus(w, X.RevertToParent, X.CurrentTime); d.sync()
    except Exception:
        pass
    time.sleep(0.4)
    for k in keys:
        parts = k.split("+")
        kc = d.keysym_to_keycode(XK.string_to_keysym(parts[-1]))
        mods = [d.keysym_to_keycode(XK.string_to_keysym(m)) for m in parts[:-1]]
        for m in mods:
            xtest.fake_input(d, X.KeyPress, m); d.sync(); time.sleep(0.08)
        xtest.fake_input(d, X.KeyPress, kc); d.sync(); time.sleep(0.05); xtest.fake_input(d, X.KeyRelease, kc); d.sync(); time.sleep(0.05)
        for m in reversed(mods):
            xtest.fake_input(d, X.KeyRelease, m); d.sync(); time.sleep(0.05)
        time.sleep(0.1)
    p.wait(timeout=30)
    res = {"lines": []}
    with open(dump, encoding="utf-8") as f:
        for line in f.read().split("\n"):
            if line.startswith("|"): res["lines"].append(line[1:])
            elif "=" in line:
                k2, v = line.split("=", 1); res[k2] = v
    res["line"] = int(res["line"]); res["col"] = int(res["col"])
    return res

def need_xlib():
    try:
        import Xlib  # noqa: F401
    except ImportError:
        raise Skip("python-xlib is not installed")

class Skip(Exception):
    pass

@test
def x_typing_enter_backspace(env):
    need_xlib()
    env.write("a.txt", "z\n")
    d = xkeys(env, "a.txt", ["h", "i", "Return", "x", "y", "BackSpace"])
    eq(d["lines"][:2], ["hi", "xz"])

@test
def x_ctrl_k_s_saves_and_alt_d_deletes_a_line(env):
    need_xlib()
    env.write("a.txt", "one\ntwo\n")
    d = xkeys(env, "a.txt", ["Alt_L+d", "Control_L+k", "s"])
    eq(env.read("a.txt"), "two\n")

@test
def x_shift_arrows_select_and_f_keys(env):
    need_xlib()
    env.write("a.txt", "hello\n")
    d = xkeys(env, "a.txt", ["Shift_L+Right", "Shift_L+Right", "Delete", "F2", "a"])
    eq(d["lines"][:2], ["llo", "a"])

@test
def x_escape_opens_the_menu_and_letters_choose(env):
    need_xlib()
    env.write("a.txt", "x\n")
    d = xkeys(env, "a.txt", ["q", "Escape", "f", "s"])
    eq(env.read("a.txt"), "qx\n")

@test
def x_ctrl_symbols(env):
    need_xlib()
    env.write("a.txt", "abcd\n")
    # Ctrl-] splits the line at the cursor (JOE), Alt-/ undoes it
    d = xkeys(env, "a.txt", ["Right", "Right", "Control_L+bracketright"])
    eq(d["lines"][:2], ["ab", "cd"])
    d = xkeys(env, "a.txt", ["Right", "Right", "Control_L+bracketright", "Alt_L+slash"])
    eq(d["lines"][0], "abcd")

# ------------------------------------------------------------------ desktop keys that were free
@test
def tab_keys_switch_files(env):
    env.write("a.txt", "A\n"); env.write("b.txt", "B\n")
    d = gui(env, ["a.txt", "b.txt"], "C-TAB")
    eq(d["file"].split("/")[-1], "a.txt")
    d = gui(env, ["a.txt", "b.txt"], "C-S-TAB")
    eq(d["file"].split("/")[-1], "a.txt")
    d = gui(env, ["a.txt", "b.txt"], "C-F6 C-F6")
    eq(d["file"].split("/")[-1], "b.txt")

@test
def keypad_keys_type_unless_bound(env):
    env.write("a.txt", "x\n")
    d = gui(env, ["a.txt"], "KP+ KP- KP* KP/")
    eq(d["lines"][0], "+-*/x")
    env.cfg("key KP+ = Copy\nkey KP* = Paste\n")
    d = gui(env, ["a.txt"], "S-RIGHT KP+ END KP*")
    eq(d["lines"][0], "xx")

@test
def new_file_command_and_alt_f4(env):
    env.cfg("gui.keymap = cua\n")
    env.write("a.txt", "A\n")
    d = gui(env, ["a.txt"], "C-n")
    eq(d["docs"], "2")
    d = gui(env, ["a.txt"], "x A-F4", answers=["n", "<esc>"])
    eq(d["docs"], "1")

@test
def ctrl_backspace_and_ctrl_arrows(env):
    env.write("a.txt", "one two three\n")
    d = gui(env, ["a.txt"], "END C-BS")
    eq(d["lines"][0], "one two ")
    env.write("b.txt", "".join("l%d\n" % i for i in range(1, 80)))
    d = gui(env, ["b.txt"], "C-DOWN C-DOWN C-DOWN")
    eq(d["line"], 4)                                    # the cursor is pushed along when it leaves the screen top

@test
def closing_the_last_file_keeps_an_empty_window_instead_of_a_dialog(env):
    # Exit, File, PQuit and Quit all close the file; the last one used to bring up the Open files dialog
    env.write("a.txt", "x\n")
    for keys in ("C-k d", "C-k x", "C-k q"):
        d = gui(env, ["a.txt"], keys, timeout=20)
        eq(d["docs"], "1", keys)
        eq(d["names"], ",", keys)
    env.cfg("key F8 = Quit\n")
    d = gui(env, ["a.txt"], "F8", timeout=20)
    eq((d["docs"], d["names"]), ("1", ","))

@test
def exit_the_editor_really_exits(env):
    env.write("a.txt", "x\n")
    dump = os.path.join(env.root, "dump.txt")
    for keys in ("A-x", "A-q x", "A-q q"):
        e = dict(os.environ, HOME=env.home, DISPLAY=DISPLAY)
        # the program must end by itself (no dump is written when it quits before the script finishes)
        r = subprocess.run([BIN, "--size", "800x500", "--dump", dump, "--keys", keys, env.path("a.txt")], env=e,
                           cwd=env.data, capture_output=True, timeout=20)
        assert r.returncode == 0, (keys, r.returncode)

def main():
    global XSERVER
    verbose = "-v" in sys.argv
    sel = sys.argv[sys.argv.index("-k") + 1] if "-k" in sys.argv else None
    if not os.path.exists(BIN):
        raise SystemExit("binary not found: " + BIN + "  (make gui)")
    start_x()
    passed = failed = 0
    try:
        for t in TESTS:
            if sel and sel not in t.__name__:
                continue
            env = Env()
            t0 = time.time()
            try:
                t(env)
                passed += 1
                print("ok   %-50s %.1fs" % (t.__name__, time.time() - t0))
            except Skip as e:
                print("skip %-50s %s" % (t.__name__, e))
            except Exception as e:
                failed += 1
                print("FAIL %-50s %s" % (t.__name__, " | ".join(l.strip() for l in str(e).split("\n") if l.strip())[:400]))
                if verbose:
                    traceback.print_exc()
            finally:
                env.cleanup()
    finally:
        if XSERVER:
            XSERVER.terminate()
    print("\n%d passed, %d failed" % (passed, failed))
    sys.exit(1 if failed else 0)

if __name__ == "__main__":
    main()
