program mkeditg;
{$mode objfpc}{$H+}
{$IFDEF MSWINDOWS}{$APPTYPE GUI}{$ENDIF}  { no console window on Windows }
{ mkeditg - the graphical mkedit (Lazarus / LCL, BGRABitmap and BGRAControls) on the mkedit editor core }
uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, bgracontrols, uMain;

{$R *.res}

var
  MainForm: TMainForm;

begin
  RequireDerivedFormResource := False;
  Application.Title := 'mkeditg';
  Application.Initialize;
  ParseCommandLine(CmdLineGlobal);
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
