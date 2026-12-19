{ WalkerCut26: playback with sound through libVLC (VLC 3.0).

  On Windows the library is the folder vlc next to the program (libvlc.dll, libvlccore.dll,
  plugins); on Linux the libvlc.so.5 of the system. Without it the program works, only playback
  is not offered.

  The picture goes into a window of the program (View): set_hwnd on Windows, set_xwindow on
  Linux (GTK2). All the calls are made from the main thread; the state is read by a timer, no
  events of libVLC are used. }
unit wcplayer;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Controls, ctypes, libvlc;

type
  TPlayerState = (psNone, psOpening, psPlaying, psPaused, psEnded, psError);

  TVideoPlayer = class
  private
    FInstance: plibvlc_instance_t;
    FPlayer: plibvlc_media_player_t;
    FView: TWinControl;
    FTried, FReady: Boolean;
    FErrorText: string;
    FVolume: Integer;             { 0..100, kept between the plays }
    FRate: Double;                { 1: normal speed }
    function LibraryPath: string;
    procedure ReleasePlayer;
  public
    constructor Create(View: TWinControl);
    destructor Destroy; override;
    { loads libVLC on the first call; False: not found (ErrorText tells why) }
    function Available: Boolean;
    { starts the file at Seconds (the start-time option of VLC: exact to the frame) }
    function PlayFrom(const FileName: string; Seconds: Double): Boolean;
    procedure Pause;
    procedure Resume;
    procedure Stop;
    procedure Seek(Seconds: Double);
    procedure SetVolume(Percent: Integer);
    procedure SetRate(Rate: Double);
    { seconds, -1 if not known }
    function Position: Double;
    function State: TPlayerState;
    function Version: string;
    property ErrorText: string read FErrorText;
    property Rate: Double read FRate;
  end;

implementation

{$IFDEF LCLGTK2}
uses
  gtk2, gdk2x;
{$ENDIF}

var
  PointFormat: TFormatSettings;

constructor TVideoPlayer.Create(View: TWinControl);
begin
  inherited Create;
  FView := View;
  FVolume := 100;
  FRate := 1;
end;

destructor TVideoPlayer.Destroy;
begin
  ReleasePlayer;
  if FInstance <> nil then
    libvlc_release(FInstance);
  { the library stays loaded until the program ends: unloading VLC at exit is not safe }
  inherited Destroy;
end;

function TVideoPlayer.LibraryPath: string;
begin
  {$IFDEF WINDOWS}
  Result := ExtractFilePath(ParamStr(0)) + 'vlc' + PathDelim + 'libvlc.dll';
  {$ELSE}
  Result := 'libvlc.so.5';
  {$ENDIF}
end;

function TVideoPlayer.Available: Boolean;
const
  OptionCount = 9;
  Options: array[0..OptionCount - 1] of PChar = (
    '--quiet', '--no-video-title-show', '--no-osd', '--no-spu', '--no-sub-autodetect-file',
    '--no-snapshot-preview', '--no-stats', '--no-media-library',
    {$IFDEF UNIX}
    '--no-xlib'   { the window toolkit uses Xlib from another thread }
    {$ELSE}
    '--no-video-deco'
    {$ENDIF}
  );
begin
  if FTried then
    Exit(FReady);
  FTried := True;
  FReady := False;
  {$IFDEF WINDOWS}
  if not FileExists(LibraryPath) then
  begin
    FErrorText := LibraryPath;
    Exit;
  end;
  {$ENDIF}
  try
    Loadlibvlc(LibraryPath);
  except
    on Error: Exception do
    begin
      FErrorText := Error.Message;
      Exit;
    end;
  end;
  if (libvlc_new = nil) or (libvlc_media_player_play = nil) then
  begin
    FErrorText := LibraryPath;
    Exit;
  end;
  FInstance := libvlc_new(OptionCount, Ppcchar(@Options[0]));
  if FInstance = nil then
  begin
    FErrorText := 'libvlc_new';
    if libvlc_errmsg <> nil then
      FErrorText := FErrorText + ': ' + string(PChar(libvlc_errmsg()));
    Exit;
  end;
  FReady := True;
  Result := True;
end;

function TVideoPlayer.Version: string;
begin
  Result := '';
  if FReady and (libvlc_get_version <> nil) then
    Result := string(PChar(libvlc_get_version()));
end;

procedure TVideoPlayer.ReleasePlayer;
begin
  if FPlayer = nil then
    Exit;
  libvlc_media_player_stop(FPlayer);
  libvlc_media_player_release(FPlayer);
  FPlayer := nil;
end;

function TVideoPlayer.PlayFrom(const FileName: string; Seconds: Double): Boolean;
var
  MediaItem: plibvlc_media_t;
  StartOption: string;
  {$IFDEF LCLGTK2}
  Widget: PGtkWidget;
  {$ENDIF}
begin
  Result := False;
  FErrorText := '';
  if not Available then
    Exit;
  ReleasePlayer;
  { the path in UTF-8, as the strings of the program }
  MediaItem := libvlc_media_new_path(FInstance, pcchar(PChar(FileName)));
  if MediaItem = nil then
  begin
    FErrorText := FileName;
    Exit;
  end;
  if Seconds > 0 then
  begin
    StartOption := ':start-time=' + FormatFloat('0.000', Seconds, PointFormat);
    libvlc_media_add_option(MediaItem, pcchar(PChar(StartOption)));
  end;
  FPlayer := libvlc_media_player_new_from_media(MediaItem);
  libvlc_media_release(MediaItem);
  if FPlayer = nil then
  begin
    FErrorText := FileName;
    Exit;
  end;
  { the clicks and keys stay with the window of the program }
  if libvlc_video_set_mouse_input <> nil then
    libvlc_video_set_mouse_input(FPlayer, 0);
  if libvlc_video_set_key_input <> nil then
    libvlc_video_set_key_input(FPlayer, 0);
  {$IFDEF WINDOWS}
  libvlc_media_player_set_hwnd(FPlayer, Pointer(FView.Handle));
  {$ENDIF}
  {$IFDEF LCLGTK2}
  Widget := PGtkWidget(FView.Handle);
  if (Widget <> nil) and (Widget^.window <> nil) then
    libvlc_media_player_set_xwindow(FPlayer, gdk_window_xwindow(Widget^.window));
  {$ENDIF}
  if libvlc_media_player_play(FPlayer) <> 0 then
  begin
    FErrorText := FileName;
    ReleasePlayer;
    Exit;
  end;
  { every play is a new player: the volume and the speed are given again }
  SetVolume(FVolume);
  SetRate(FRate);
  Result := True;
end;

procedure TVideoPlayer.Pause;
begin
  if FPlayer <> nil then
    libvlc_media_player_set_pause(FPlayer, 1);
end;

procedure TVideoPlayer.Resume;
begin
  if FPlayer <> nil then
    libvlc_media_player_set_pause(FPlayer, 0);
end;

procedure TVideoPlayer.Stop;
begin
  ReleasePlayer;
end;

procedure TVideoPlayer.Seek(Seconds: Double);
begin
  if FPlayer = nil then
    Exit;
  if Seconds < 0 then
    Seconds := 0;
  libvlc_media_player_set_time(FPlayer, Round(Seconds * 1000));
end;

procedure TVideoPlayer.SetVolume(Percent: Integer);
begin
  if Percent < 0 then
    Percent := 0;
  FVolume := Percent;
  if (FPlayer <> nil) and (libvlc_audio_set_volume <> nil) then
    libvlc_audio_set_volume(FPlayer, Percent);
end;

{ the sound keeps its pitch: the scaletempo filter of VLC }
procedure TVideoPlayer.SetRate(Rate: Double);
begin
  if Rate <= 0 then
    Rate := 1;
  FRate := Rate;
  if (FPlayer <> nil) and (libvlc_media_player_set_rate <> nil) then
    libvlc_media_player_set_rate(FPlayer, Rate);
end;

function TVideoPlayer.Position: Double;
var
  Milliseconds: libvlc_time_t;
begin
  Result := -1;
  if FPlayer = nil then
    Exit;
  Milliseconds := libvlc_media_player_get_time(FPlayer);
  if Milliseconds >= 0 then
    Result := Milliseconds / 1000;
end;

function TVideoPlayer.State: TPlayerState;
begin
  Result := psNone;
  if FPlayer = nil then
    Exit;
  case libvlc_media_player_get_state(FPlayer) of
    libvlc_Opening, libvlc_Buffering: Result := psOpening;
    libvlc_Playing: Result := psPlaying;
    libvlc_Paused: Result := psPaused;
    libvlc_Ended, libvlc_Stopped: Result := psEnded;
    libvlc_Error: Result := psError;
  else
    Result := psOpening;
  end;
end;

initialization
  PointFormat := DefaultFormatSettings;
  PointFormat.DecimalSeparator := '.';
  PointFormat.ThousandSeparator := #0;
end.
