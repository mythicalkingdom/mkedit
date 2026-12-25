# mkedit - a QEdit style editor for the terminal (mkedit) and a GUI version of it (mkeditg), Free Pascal
#   make              build the terminal editor into ./build/mkedit
#   make gui          build the GUI editor, build/mkeditg (needs Lazarus, BGRABitmap and BGRAControls, see gui/README.md)
#   make install      install mkedit (and mkeditg, its menu entry and icons, if `make gui` built it)   (PREFIX=/usr/local, DESTDIR for packaging)
#   make uninstall    remove them again
#   make deb          build a Debian package, build/mkedit_<version>_<arch>.deb (builds and includes mkeditg when Lazarus is there)
#   make win          cross-compile build/mkeditg.exe for 64 bit Windows on Linux (tools/cross-win64.sh)
#   make installer    that, and the Inno Setup installer under wine: installer/Output/mkeditg-<version>-setup.exe
#   make test         behavioural tests of the terminal editor on a pty (python3 + `pip install pyte`)
#   make test-gui     behavioural tests of the GUI editor on a nested X server (Xephyr)
#   make doctest      randomized test of the sliding buffer and undo log (no terminal needed)
#   make clean
.DEFAULT_GOAL := mkedit
FPC    ?= fpc
FLAGS  ?= -O2 -XX -CX -Xs -FU$(BUILD)
PREFIX ?= /usr/local
BINDIR ?= $(PREFIX)/bin
DOCDIR ?= $(PREFIX)/share/doc/mkedit
DESTDIR ?=

SRC     = src
BUILD   = build
BIN     = $(BUILD)/mkedit

MKRTL   = mkrtl
MKTUI   = mktui
MKDOC   = mkdoc
MKGUI   = mkgui
SOURCES = $(wildcard $(SRC)/*.pas) $(wildcard $(SRC)/*.inc) $(wildcard $(MKRTL)/src/*.pas) $(wildcard $(MKTUI)/src/*.pas) $(wildcard $(MKDOC)/src/*.pas) $(wildcard $(MKGUI)/src/*.pas) $(MKRTL)/src/MKFile.pas $(MKTUI)/src/TuiScreen.pas
UNITS   = -Fu$(SRC) -Fi$(SRC) -Fu$(MKRTL)/src -Fi$(MKRTL)/src -Fu$(MKTUI)/src -Fi$(MKTUI)/src

# the base units and the terminal library are git submodules
$(MKTUI)/src/TuiScreen.pas:
	git submodule update --init $(MKTUI)

$(MKDOC)/src/uMarkdown.pas:
	git submodule update --init $(MKDOC)

$(MKGUI)/src/uRichView.pas:
	git submodule update --init $(MKGUI)

$(MKRTL)/src/MKFile.pas:
	git submodule update --init $(MKRTL)

$(BIN): $(SOURCES)
	@mkdir -p $(BUILD)
	$(FPC) $(FLAGS) $(UNITS) -o$(BIN) $(SRC)/mkedit.pas

mkedit: $(BIN)

gui: $(wildcard gui/*.pas) $(wildcard gui/*.lpr) $(SOURCES)
	mkdir -p $(BUILD)/gui-units
	lazbuild --ws=gtk2 gui/mkeditg.lpi

install: $(BIN)
	install -d $(DESTDIR)$(BINDIR) $(DESTDIR)$(DOCDIR)
	install -m 755 $(BIN) $(DESTDIR)$(BINDIR)/mkedit
	@if [ -x $(BUILD)/mkeditg ]; then \
	  install -m 755 $(BUILD)/mkeditg $(DESTDIR)$(BINDIR)/mkeditg; echo installed mkeditg; \
	  install -d $(DESTDIR)$(PREFIX)/share/applications $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps; \
	  install -m 644 tools/mkeditg.desktop $(DESTDIR)$(PREFIX)/share/applications/mkeditg.desktop; \
	  install -m 644 icons/mkeditg.svg $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/mkeditg.svg; \
	  for n in 16 32 48 64 128 256; do install -d $(DESTDIR)$(PREFIX)/share/icons/hicolor/$${n}x$${n}/apps; \
	    install -m 644 icons/mkeditg-$$n.png $(DESTDIR)$(PREFIX)/share/icons/hicolor/$${n}x$${n}/apps/mkeditg.png; done; \
	else echo 'mkeditg (the GUI editor) not installed (not built: run make gui first, it needs Lazarus)'; fi
	install -m 644 README.md LICENSE mkedit.cfg $(DESTDIR)$(DOCDIR)/

uninstall:
	rm -f $(DESTDIR)$(BINDIR)/mkedit $(DESTDIR)$(BINDIR)/mkeditg
	rm -f $(DESTDIR)$(PREFIX)/share/applications/mkeditg.desktop $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/mkeditg.svg
	for n in 16 32 48 64 128 256; do rm -f $(DESTDIR)$(PREFIX)/share/icons/hicolor/$${n}x$${n}/apps/mkeditg.png; done
	rm -f $(DESTDIR)$(DOCDIR)/README.md $(DESTDIR)$(DOCDIR)/LICENSE $(DESTDIR)$(DOCDIR)/mkedit.cfg
	rmdir $(DESTDIR)$(DOCDIR) 2>/dev/null || true

# the package includes mkeditg: it is built first (a machine without Lazarus gets a package without the GUI)
deb: $(BIN)
	@$(MAKE) gui || echo "mkeditg could not be built (Lazarus with BGRABitmap and BGRAControls is needed): packaging without it"
	tools/mkdeb.sh

# Windows, cross-compiled on Linux (see tools/cross-win64.sh): build/mkeditg.exe (win) and the Inno Setup installer,
# built under wine (installer)
win:
	tools/cross-win64.sh

installer:
	tools/cross-win64.sh installer

# Engine stress test (no terminal needed)
doctest: $(SOURCES)
	@mkdir -p $(BUILD)
	$(FPC) -O2 -FU$(BUILD) $(UNITS) -o$(BUILD)/doctest tests/doctest.pas
	DOCTEST_FILE=$(BUILD)/doctest.tmp $(BUILD)/doctest

# Behavioural tests on a pseudo-terminal (needs python3 and `pip install pyte`)
test: $(BIN)
	MKEDIT_BIN=$(CURDIR)/$(BIN) python3 tests/run_tests.py

# The GUI on a nested X server (Xephyr), driven by command line options (see mkeditg --help)
test-gui:
	MKEDITG_BIN=$(CURDIR)/$(BUILD)/mkeditg python3 tests/gui_tests.py

clean:
	rm -rf $(BUILD)

.PHONY: mkedit gui win installer install uninstall deb doctest test test-gui clean
