unit uSys;
{$mode objfpc}{$H+}
{ The few operating system calls the editor core makes, in one place so that the core also builds on Windows.
  (The Windows branches have not been compiled or run.) }

interface

uses SysUtils;

{ open for reading without taking any lock (other programs may still use the file); THandle(-1) on failure }
function SysOpenRead(const Path: string): THandle;
{ create (or empty) a file; Mode is the Unix permission, rw opens it for reading too }
function SysCreate(const Path: string; Mode: Integer; RW: Boolean): THandle;
procedure SysFsync(H: THandle);
{ rename, replacing an existing Dest; False on failure }
function SysRename(const Src, Dest: string): Boolean;
{ give Dest the permissions of Like }
procedure SysCopyMode(const Like, Dest: string);
{ where a symbolic link points, '' if Path is not a link }
function SysReadLink(const Path: string): string;
{ run a command line through the shell and wait; its exit status }
function SysRun(const Cmd: string): Integer;
function SysProcessID: Integer;
function SysDirWritable(const Dir: string): Boolean;
function SysTempDirDefault: string;

implementation

{$IFDEF UNIX}
uses BaseUnix, Unix;

function SysOpenRead(const Path: string): THandle;
begin
  Result := THandle(fpOpen(Path, O_RDONLY));
end;

function SysRename(const Src, Dest: string): Boolean;
begin
  Result := RenameFile(Src, Dest);
end;

function SysCreate(const Path: string; Mode: Integer; RW: Boolean): THandle;
begin
  if RW then Result := THandle(fpOpen(Path, O_RDWR or O_CREAT or O_TRUNC, Mode))
  else Result := THandle(fpOpen(Path, O_WRONLY or O_CREAT or O_TRUNC, Mode));
end;

procedure SysFsync(H: THandle);
begin
  fpFsync(H);
end;

procedure SysCopyMode(const Like, Dest: string);
var
  St: Stat;
begin
  if fpStat(Like, St) = 0 then fpChmod(Dest, St.st_mode and &7777);
end;

function SysReadLink(const Path: string): string;
begin
  Result := fpReadLink(Path);
end;

function SysRun(const Cmd: string): Integer;
var
  St: Integer;
begin
  St := fpSystem(Cmd);
  { fpSystem gives the wait status: the exit code is in the second byte }
  if St < 0 then Result := -1
  else if (St and $7F) = 0 then Result := (St shr 8) and $FF
  else Result := 128 + (St and $7F);
end;

function SysProcessID: Integer;
begin
  Result := Integer(fpGetPid);
end;

function SysDirWritable(const Dir: string): Boolean;
begin
  Result := fpAccess(Dir, W_OK) = 0;
end;

function SysTempDirDefault: string;
begin
  Result := '/tmp';
end;
{$ELSE}
uses Windows;

function SysOpenRead(const Path: string): THandle;
begin
  { FILE_SHARE_DELETE lets the editor rename or replace the file while it still reads from it (saving does) }
  Result := CreateFileW(PWideChar(UnicodeString(Path)), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
end;

function SysRename(const Src, Dest: string): Boolean;
begin
  Result := MoveFileExW(PWideChar(UnicodeString(Src)), PWideChar(UnicodeString(Dest)), MOVEFILE_REPLACE_EXISTING);
end;

function SysCreate(const Path: string; Mode: Integer; RW: Boolean): THandle;
begin
  Result := FileCreate(Path);
end;

procedure SysFsync(H: THandle);
begin
  FlushFileBuffers(H);
end;

procedure SysCopyMode(const Like, Dest: string);
begin
end;

function SysReadLink(const Path: string): string;
begin
  Result := '';
end;

function SysRun(const Cmd: string): Integer;
begin
  Result := ExecuteProcess(SysUtils.GetEnvironmentVariable('COMSPEC'), '/c ' + Cmd);
end;

function SysProcessID: Integer;
begin
  Result := Integer(GetCurrentProcessId);
end;

function SysDirWritable(const Dir: string): Boolean;
begin
  Result := DirectoryExists(Dir);
end;

function SysTempDirDefault: string;
begin
  Result := GetTempDir(False);
end;
{$ENDIF}

end.
