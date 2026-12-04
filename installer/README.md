# Windows installer

An [Inno Setup](https://jrsoftware.org/isinfo.php) 6 installer for the 64 bit Windows build of the graphical editor
`mkeditg.exe`: a Start menu entry (and a desktop shortcut if asked) and an uninstaller. It installs for the current
user by default (no administrator needed). Settings (`%APPDATA%\mkedit\mkedit.cfg`) are left alone when uninstalling.

## Building it

1. A 64 bit Free Pascal / Lazarus on the PATH (`fpc -iTP` must print `x86_64`) with BGRABitmap and BGRAControls, as for
   `build.bat` (see `gui\README.md`).
2. Inno Setup 6: `winget install JRSoftware.InnoSetup`.
3. Run `installer\build-installer.bat`, or let GitHub build it: see below. It reads the version from `src\uApp.pas`, builds `mkeditg.exe` with
   `build.bat`, and compiles `mkeditg.iss` into `installer\Output\mkeditg-<version>-setup.exe`.

The installer is unsigned, so Windows SmartScreen may warn on first run ("More info", "Run anyway").

## Building it on Linux (cross compiler and wine)

`make installer` (or `tools/cross-win64.sh installer`) cross-compiles `build/mkeditg.exe` with a Free Pascal cross compiler
(fpcupdeluxe) and runs Inno Setup under wine, giving `installer/Output/mkeditg-<version>-setup.exe` in about 10 seconds.
`make win` builds only the exe. The terminal editor `mkedit` is Unix only and is not part of the Windows build. See the
headers of `tools/cross-win64.sh` and `tools/lazbuild-win64.sh` for what they need (the same set-up as mklist: the
cross compiler, mingw-w64 binutils, Lazarus sources, the BGRA packages, wine with Inno Setup); the first run builds the
Windows units into `~/.local/share/fpc-win64`, shared by all projects. The exe built this way starts and saves a file
under wine.

## Building it on GitHub

`.github/workflows/windows-installer.yml` builds the installer on a Windows runner (Lazarus from `setup-lazarus`, BGRABitmap and
BGRAControls cloned, Inno Setup from Chocolatey) and the `.deb` on Ubuntu, on a push to main that touches the editor or the
installer and from the Actions tab (*Run workflow*). It is a check that both still build; the files are kept as build
artifacts for 14 days. Releases are made with `tools/release.sh` (below), not by the workflow.

## Releasing

Bump `VERSION` in `src/uApp.pas`, commit and push, then `tools/release.sh -n` (build only) or `tools/release.sh`: it builds the
`.deb` and, with the cross compiler and wine, the installer, tags `v<VERSION>`, pushes the tag and creates the GitHub release with
both files attached.

**None of the Windows build has been tried**: the editor core has Windows branches (`src\uSys.pas`, the config
folder) that have not been compiled or run, and neither has this script. Test it, for example in Windows Sandbox:
install, open a file, edit and save it, then uninstall.
