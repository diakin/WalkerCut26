{ WalkerCut26 - лёгкий видеоредактор: резать, склеивать, уменьшать и перекодировать видео.
  A light video editor: cut, join, shrink and re-encode videos.

  Lazarus (Free Pascal + LCL), Windows 7 и новее (64 бита) и Linux. Видео обрабатывают
  ffmpeg и ffprobe рядом с программой. План - PLAN.md, сборка - src/build.sh.
  Copyright (C) 2026 diakin, GNU LGPL 2.1 или более поздняя (LICENSE). }
program walkercut26;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Interfaces, Forms, wclang, wcffmpeg, wcjoin, wcplayer, wcmain;

{$IFDEF WINDOWS}
{$R walkercut26_res.res} { the icon and the manifest: walkercut26.rc, compiled by build.sh (windres) }
{$ENDIF}

begin
  RequireDerivedFormResource := False;
  Application.Title := 'WalkerCut26';
  Application.Scaled := True;
  Application.Initialize;
  Application.CreateForm(TMainWindow, MainWindow);
  Application.Run;
end.
