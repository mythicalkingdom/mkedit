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

## Building it on GitHub

`.github/workflows/windows-installer.yml` does all of the above on a Windows runner (Lazarus from `setup-lazarus`,
BGRABitmap and BGRAControls cloned, Inno Setup from Chocolatey): on a push to main that touches the editor or the
installer, from the Actions tab (*Windows installer*, *Run workflow*), and when a tag `vX.Y.Z` is pushed, which also attaches
the installer to a release. The tag must equal `VERSION` in `src/uApp.pas` (`v0.1.0` for `0.1.0`), otherwise the run
stops. The installer is kept as a build artifact for 14 days.

**None of the Windows build has been tried**: the editor core has Windows branches (`src\uSys.pas`, the config
folder) that have not been compiled or run, and neither has this script. Test it, for example in Windows Sandbox:
install, open a file, edit and save it, then uninstall.
