#!/bin/sh
# Build a Debian package from the build/ directory:  tools/mkdeb.sh  (or make deb)
#   build/mkedit_<version>_<arch>.deb  with the terminal editor, the documents and, if build/mkeditg exists
#   (make gui), the GUI editor with its menu entry.  Run make (and make gui) first.
set -e
cd "$(dirname "$0")/.."
[ -x build/mkedit ] || { echo "build first: make"; exit 1; }
VERSION=$(sed -n "s/^ *VERSION = '\(.*\)';/\1/p" src/uApp.pas | head -1)
ARCH=$(dpkg --print-architecture)
STAGE=build/deb-stage
OUT=build/mkedit_${VERSION}_${ARCH}.deb
[ -d "$STAGE" ] && rm -r "$STAGE"
make install DESTDIR="$STAGE" PREFIX=/usr > /dev/null
# no debug symbols (the GUI binary is 60 MB with them)
for f in "$STAGE"/usr/bin/*; do strip --strip-unneeded "$f"; done
cat > "$STAGE/usr/share/doc/mkedit/copyright" <<EOT
Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
Upstream-Name: mkedit
Source: https://github.com/mythicalkingdom/mkedit

Files: *
Copyright: 2026 The mkedit authors
License: GPL-3
 This program is free software: you can redistribute it and/or modify it under the terms of the GNU General
 Public License version 3 as published by the Free Software Foundation.
 .
 On Debian systems the full text of the GNU General Public License version 3 is in
 /usr/share/common-licenses/GPL-3.
EOT
rm -f "$STAGE/usr/share/doc/mkedit/LICENSE"
MAINT="${DEBFULLNAME:-mkedit} <${DEBEMAIL:-noreply@users.noreply.github.com}>"
cat > "$STAGE/usr/share/doc/mkedit/changelog" <<EOT
mkedit ($VERSION) unstable; urgency=low

  * Release $VERSION. History: github.com/mythicalkingdom/mkedit

 -- $MAINT  $(date -R)
EOT
gzip -9n "$STAGE/usr/share/doc/mkedit/changelog"
DEPS="libc6"
DESC="QEdit style text editor for the terminal"
if [ -x "$STAGE/usr/bin/mkeditg" ]; then
  DEPS="$DEPS, libgtk2.0-0t64 | libgtk2.0-0"
  DESC="$DESC, with a GUI version"
fi
SIZE=$(du -sk "$STAGE" | cut -f1)
mkdir -p "$STAGE/DEBIAN"
cat > "$STAGE/DEBIAN/control" <<EOT
Package: mkedit
Version: $VERSION
Section: editors
Priority: optional
Architecture: $ARCH
Depends: $DEPS
Installed-Size: $SIZE
Maintainer: $MAINT
Homepage: https://github.com/mythicalkingdom/mkedit
Description: $DESC
 mkedit follows QEdit 2.x, the DOS "quick editor": the same keys and pull-down
 menus, line, stream and column blocks, a kill buffer, macros and windows. It
 edits files of any size through a sliding 64K window, has undo and redo,
 build, grep and tag tools, and keys borrowed from JOE. mkeditg, when
 present, is the graphical version on the same editing core.
EOT
find "$STAGE" -type d -exec chmod 755 {} +
find "$STAGE/usr/share" -type f -exec chmod 644 {} +
fakeroot dpkg-deb --build --root-owner-group "$STAGE" "$OUT" > /dev/null
rm -r "$STAGE"
echo "$OUT"
dpkg-deb --info "$OUT" | sed -n '1,/Description/p' | grep -E "Package|Version|Architecture|Depends|Installed|Size"
