{ WalkerCut26: FFmpeg as separate programs.

  - ToolPath: ffmpeg and ffprobe next to the program, otherwise in PATH;
  - ProbeMedia: what the file holds (ffprobe, JSON);
  - TFrameGrabber: one frame at a given time as a picture, in the background;
  - TExportJob: an export with its progress (-progress pipe:1) and cancel;
  - BuildExportArgs: the parameters of ffmpeg for a piece of a file;
  - FormatTime, ParseTime: times like 1:23:45.678.

  The programs run through TProcessUTF8 (LazUtils): file names with Cyrillic letters reach
  ffmpeg intact on Windows. }
unit wcffmpeg;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Process, Pipes, UTF8Process, fpjson, jsonparser, Graphics;

type
  TMediaInfo = record
    Valid: Boolean;
    FileName: string;
    ErrorText: string;
    Duration: Double;          { seconds }
    FileSize: Int64;           { bytes }
    BitRate: Int64;            { bits a second }
    Container: string;
    HasVideo, HasAudio: Boolean;
    VideoCodec: string;
    Width, Height: Integer;
    FrameRate: Double;         { frames a second, 0 if unknown }
    AudioCodec: string;
    AudioChannels, AudioRate: Integer;
  end;

  { One frame at a time: Request starts ffmpeg; a newer Request while it runs waits and replaces
    the older one; Poll (from a timer) gives the picture when ffmpeg is done. }
  TFrameGrabber = class
  private
    FProcess: TProcessUTF8;
    FOutput: TMemoryStream;
    FPending: Boolean;
    FPendingFile: string;
    FPendingTime: Double;
    FPendingHeight: Integer;
    FLastTime: Double;
    procedure StartProcess(const FileName: string; Seconds: Double; MaxHeight: Integer);
    procedure ReadOutput;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Request(const FileName: string; Seconds: Double; MaxHeight: Integer);
    { True when a new frame is in Picture; Failed: ffmpeg gave no picture }
    function Poll(Picture: TPicture; out Failed: Boolean): Boolean;
    function Busy: Boolean;
    property LastTime: Double read FLastTime;
  end;

  TExportState = (esIdle, esRunning, esDone, esFailed, esCanceled);

  TExportJob = class
  private
    FProcess: TProcessUTF8;
    FState: TExportState;
    FLength: Double;
    FDoneSeconds: Double;
    FSpeed: string;
    FLineBuffer: string;
    FErrorText: string;
    FTarget: string;
    FWorkDir: string;
    FStartTick: QWord;
    procedure ReadPipes;
    procedure TakeLine(const Line: string);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Start(const Args: array of string; LengthSeconds: Double; const Target: string);
    procedure Poll;
    procedure Cancel;
    function Fraction: Double;
    function SecondsLeft: Double;   { -1 if not known yet }
    property State: TExportState read FState;
    property Speed: string read FSpeed;
    property ErrorText: string read FErrorText;
    property Target: string read FTarget;
    { the current folder of ffmpeg ('' : not set); the two-pass log is written there }
    property WorkDir: string read FWorkDir write FWorkDir;
  end;

  TExportMode = (emFast, emAccurate);

  TExportSettings = record
    Mode: TExportMode;
    MaxHeight: Integer;        { 0: as in the source }
    Crf: Integer;
    Preset: string;
    TargetMB: Integer;         { > 0: fit the file into so many MB (two passes, a bit rate) instead of the CRF }
  end;

function ToolPath(const ToolName: string): string;
function ToolsFound: Boolean;
function ProbeMedia(const FileName: string): TMediaInfo;
function BuildExportArgs(const Source, Target: string; StartSeconds, LengthSeconds: Double;
  const Settings: TExportSettings; const Media: TMediaInfo): TStringArray;
function FormatTime(Seconds: Double; WithMilliseconds: Boolean = True): string;
function ParseTime(const Text: string; out Seconds: Double): Boolean;
function SecondsArg(Seconds: Double): string;
function SizeText(Bytes: Int64): string;

implementation

var
  PointFormat: TFormatSettings;

function ToolPath(const ToolName: string): string;
var
  ExeName: string;
begin
  {$IFDEF WINDOWS}
  ExeName := ToolName + '.exe';
  {$ELSE}
  ExeName := ToolName;
  {$ENDIF}
  Result := ExtractFilePath(ParamStr(0)) + ExeName;
  if FileExists(Result) then
    Exit;
  Result := ExeSearch(ExeName, GetEnvironmentVariable('PATH'));
end;

function ToolsFound: Boolean;
begin
  Result := (ToolPath('ffmpeg') <> '') and (ToolPath('ffprobe') <> '');
end;

function SecondsArg(Seconds: Double): string;
begin
  if Seconds < 0 then
    Seconds := 0;
  Result := FormatFloat('0.000', Seconds, PointFormat);
end;

function FormatTime(Seconds: Double; WithMilliseconds: Boolean): string;
var
  Total: Int64;
  Hours, Minutes, Secs, Millis: Integer;
begin
  if Seconds < 0 then
    Seconds := 0;
  Total := Round(Seconds * 1000);
  Millis := Total mod 1000;
  Total := Total div 1000;
  Secs := Total mod 60;
  Total := Total div 60;
  Minutes := Total mod 60;
  Hours := Total div 60;
  if WithMilliseconds then
    Result := Format('%d:%.2d:%.2d.%.3d', [Hours, Minutes, Secs, Millis])
  else
    Result := Format('%d:%.2d:%.2d', [Hours, Minutes, Secs]);
end;

{ 1:23:45.678, 23:45, 95.5, 95,5 }
function ParseTime(const Text: string; out Seconds: Double): Boolean;
var
  Parts: TStringArray;
  Clean: string;
  Value: Double;
  Index: Integer;
begin
  Result := False;
  Seconds := 0;
  Clean := StringReplace(Trim(Text), ',', '.', [rfReplaceAll]);
  if Clean = '' then
    Exit;
  Parts := Clean.Split([':']);
  if Length(Parts) > 3 then
    Exit;
  for Index := 0 to High(Parts) do
  begin
    if not TryStrToFloat(Parts[Index], Value, PointFormat) then
      Exit;
    if Value < 0 then
      Exit;
    if (Index > 0) and (Value >= 60) then
      Exit;
    Seconds := Seconds * 60 + Value;
  end;
  Result := True;
end;

function SizeText(Bytes: Int64): string;
begin
  if Bytes >= 1024 * 1024 * 1024 then
    Result := FormatFloat('0.00', Bytes / (1024.0 * 1024 * 1024)) + ' GB'
  else if Bytes >= 1024 * 1024 then
    Result := FormatFloat('0.0', Bytes / (1024.0 * 1024)) + ' MB'
  else
    Result := IntToStr(Bytes div 1024) + ' KB';
end;

function NewProcess(const ToolName: string): TProcessUTF8;
begin
  Result := TProcessUTF8.Create(nil);
  Result.Executable := ToolPath(ToolName);
  Result.Options := [poUsePipes, poNoConsole];
  Result.ShowWindow := swoHide;
end;

{ Reads what is waiting in a pipe without blocking }
function ReadAvailable(Pipe: TInputPipeStream; Target: TStream): Integer;
var
  Buffer: array[0..65535] of Byte;
  Count, Available: Integer;
begin
  Result := 0;
  if Pipe = nil then
    Exit;
  Available := Pipe.NumBytesAvailable;
  while Available > 0 do
  begin
    if Available > SizeOf(Buffer) then
      Available := SizeOf(Buffer);
    Count := Pipe.Read(Buffer, Available);
    if Count <= 0 then
      Break;
    Target.WriteBuffer(Buffer, Count);
    Inc(Result, Count);
    Available := Pipe.NumBytesAvailable;
  end;
end;

{ Runs a tool to its end and returns its standard output }
function RunTool(const ToolName: string; const Args: array of string; out Output: string;
  out ExitCode: Integer): Boolean;
var
  Proc: TProcessUTF8;
  OutStream, ErrStream: TMemoryStream;
  Index: Integer;
begin
  Output := '';
  ExitCode := -1;
  Result := False;
  if ToolPath(ToolName) = '' then
    Exit;
  Proc := NewProcess(ToolName);
  OutStream := TMemoryStream.Create;
  ErrStream := TMemoryStream.Create;
  try
    for Index := 0 to High(Args) do
      Proc.Parameters.Add(Args[Index]);
    Proc.Execute;
    { both pipes are read while the tool runs: a full pipe would stop it }
    while Proc.Running do
    begin
      if (ReadAvailable(Proc.Output, OutStream) = 0) and (ReadAvailable(Proc.Stderr, ErrStream) = 0) then
        Sleep(5);
    end;
    ReadAvailable(Proc.Output, OutStream);
    ReadAvailable(Proc.Stderr, ErrStream);
    ExitCode := Proc.ExitStatus;
    SetLength(Output, OutStream.Size);
    if OutStream.Size > 0 then
      Move(OutStream.Memory^, Output[1], OutStream.Size);
    if ExitCode <> 0 then
    begin
      SetLength(Output, ErrStream.Size);
      if ErrStream.Size > 0 then
        Move(ErrStream.Memory^, Output[1], ErrStream.Size);
    end;
    Result := ExitCode = 0;
  finally
    ErrStream.Free;
    OutStream.Free;
    Proc.Free;
  end;
end;

function JsonText(Obj: TJSONObject; const Name: string): string;
var
  Data: TJSONData;
begin
  Result := '';
  if Obj = nil then
    Exit;
  Data := Obj.Find(Name);
  if (Data <> nil) and not (Data.JSONType in [jtNull, jtArray, jtObject]) then
    Result := Data.AsString;
end;

function JsonFloat(Obj: TJSONObject; const Name: string): Double;
begin
  Result := StrToFloatDef(JsonText(Obj, Name), 0, PointFormat);
end;

{ "30000/1001" or "25" }
function RateValue(const Text: string): Double;
var
  SlashPos: Integer;
  Top, Bottom: Double;
begin
  Result := 0;
  SlashPos := Pos('/', Text);
  if SlashPos = 0 then
    Exit(StrToFloatDef(Text, 0, PointFormat));
  Top := StrToFloatDef(Copy(Text, 1, SlashPos - 1), 0, PointFormat);
  Bottom := StrToFloatDef(Copy(Text, SlashPos + 1, MaxInt), 0, PointFormat);
  if Bottom > 0 then
    Result := Top / Bottom;
end;

function ProbeMedia(const FileName: string): TMediaInfo;
var
  Output: string;
  ExitCode, Index: Integer;
  Root: TJSONData;
  FormatObj, Stream: TJSONObject;
  Streams: TJSONArray;
  CodecType: string;
begin
  Result := Default(TMediaInfo);
  Result.FileName := FileName;
  if not RunTool('ffprobe', ['-v', 'error', '-print_format', 'json', '-show_format',
    '-show_streams', FileName], Output, ExitCode) then
  begin
    Result.ErrorText := Trim(Output);
    if Result.ErrorText = '' then
      Result.ErrorText := 'ffprobe ' + IntToStr(ExitCode);
    Exit;
  end;
  try
    Root := GetJSON(Output);
  except
    on E: Exception do
    begin
      Result.ErrorText := E.Message;
      Exit;
    end;
  end;
  try
    if not (Root is TJSONObject) then
      Exit;
    FormatObj := TJSONObject(Root).Find('format') as TJSONObject;
    Result.Duration := JsonFloat(FormatObj, 'duration');
    Result.FileSize := StrToInt64Def(JsonText(FormatObj, 'size'), 0);
    Result.BitRate := StrToInt64Def(JsonText(FormatObj, 'bit_rate'), 0);
    Result.Container := JsonText(FormatObj, 'format_long_name');
    if Result.Container = '' then
      Result.Container := JsonText(FormatObj, 'format_name');
    Streams := TJSONObject(Root).Find('streams') as TJSONArray;
    if Streams <> nil then
      for Index := 0 to Streams.Count - 1 do
      begin
        if not (Streams[Index] is TJSONObject) then
          Continue;
        Stream := TJSONObject(Streams[Index]);
        CodecType := JsonText(Stream, 'codec_type');
        if (CodecType = 'video') and not Result.HasVideo then
        begin
          { a cover picture in an audio file is a video stream too: skip it }
          if (Stream.Find('disposition') is TJSONObject) and
            (JsonText(TJSONObject(Stream.Find('disposition')), 'attached_pic') = '1') then
            Continue;
          Result.HasVideo := True;
          Result.VideoCodec := JsonText(Stream, 'codec_name');
          Result.Width := StrToIntDef(JsonText(Stream, 'width'), 0);
          Result.Height := StrToIntDef(JsonText(Stream, 'height'), 0);
          Result.FrameRate := RateValue(JsonText(Stream, 'avg_frame_rate'));
          if Result.FrameRate <= 0 then
            Result.FrameRate := RateValue(JsonText(Stream, 'r_frame_rate'));
          if (Result.Duration <= 0) then
            Result.Duration := JsonFloat(Stream, 'duration');
        end
        else if (CodecType = 'audio') and not Result.HasAudio then
        begin
          Result.HasAudio := True;
          Result.AudioCodec := JsonText(Stream, 'codec_name');
          Result.AudioChannels := StrToIntDef(JsonText(Stream, 'channels'), 0);
          Result.AudioRate := StrToIntDef(JsonText(Stream, 'sample_rate'), 0);
        end;
      end;
    Result.Valid := Result.HasVideo and (Result.Duration > 0);
    if not Result.HasVideo then
      Result.ErrorText := 'no video'
    else if Result.Duration <= 0 then
      Result.ErrorText := 'unknown duration';
  finally
    Root.Free;
  end;
end;

function BuildExportArgs(const Source, Target: string; StartSeconds, LengthSeconds: Double;
  const Settings: TExportSettings; const Media: TMediaInfo): TStringArray;
var
  Args: TStringList;
begin
  Args := TStringList.Create;
  try
    Args.Add('-hide_banner');
    Args.Add('-nostdin');
    Args.Add('-y');
    Args.Add('-loglevel');
    Args.Add('error');
    Args.Add('-nostats');
    Args.Add('-progress');
    Args.Add('pipe:1');
    { -ss before -i: a quick seek; with re-encoding still exact to the frame }
    if StartSeconds > 0 then
    begin
      Args.Add('-ss');
      Args.Add(SecondsArg(StartSeconds));
    end;
    Args.Add('-i');
    Args.Add(Source);
    Args.Add('-t');
    Args.Add(SecondsArg(LengthSeconds));
    Args.Add('-map');
    Args.Add('0:v:0');
    if Media.HasAudio then
    begin
      Args.Add('-map');
      Args.Add('0:a:0');
    end;
    if Settings.Mode = emFast then
    begin
      Args.Add('-c');
      Args.Add('copy');
      Args.Add('-avoid_negative_ts');
      Args.Add('make_zero');
    end
    else
    begin
      if (Settings.MaxHeight > 0) and (Media.Height > Settings.MaxHeight) then
      begin
        Args.Add('-vf');
        Args.Add('scale=-2:' + IntToStr(Settings.MaxHeight));
      end;
      Args.Add('-c:v');
      Args.Add('libx264');
      Args.Add('-preset');
      Args.Add(Settings.Preset);
      Args.Add('-crf');
      Args.Add(IntToStr(Settings.Crf));
      Args.Add('-pix_fmt');
      Args.Add('yuv420p');
      if Media.HasAudio then
      begin
        Args.Add('-c:a');
        Args.Add('aac');
        Args.Add('-b:a');
        Args.Add('128k');
      end;
    end;
    if SameText(ExtractFileExt(Target), '.mp4') or SameText(ExtractFileExt(Target), '.mov') then
    begin
      Args.Add('-movflags');
      Args.Add('+faststart');
    end;
    Args.Add(Target);
    Result := Args.ToStringArray;
  finally
    Args.Free;
  end;
end;

{ TFrameGrabber }

constructor TFrameGrabber.Create;
begin
  inherited Create;
  FOutput := TMemoryStream.Create;
  FLastTime := -1;
end;

destructor TFrameGrabber.Destroy;
begin
  if FProcess <> nil then
  begin
    if FProcess.Running then
      FProcess.Terminate(1);
    FProcess.Free;
  end;
  FOutput.Free;
  inherited Destroy;
end;

procedure TFrameGrabber.StartProcess(const FileName: string; Seconds: Double; MaxHeight: Integer);
begin
  FreeAndNil(FProcess);
  FOutput.Clear;
  FLastTime := Seconds;
  FProcess := NewProcess('ffmpeg');
  with FProcess.Parameters do
  begin
    Add('-hide_banner');
    Add('-nostdin');
    Add('-loglevel');
    Add('error');
    Add('-ss');
    Add(SecondsArg(Seconds));
    Add('-i');
    Add(FileName);
    Add('-frames:v');
    Add('1');
    Add('-an');
    Add('-sn');
    Add('-vf');
    Add('scale=-2:''min(' + IntToStr(MaxHeight) + ',ih)'',format=bgr24');
    Add('-f');
    Add('image2pipe');
    Add('-c:v');
    Add('bmp');
    Add('pipe:1');
  end;
  try
    FProcess.Execute;
  except
    FreeAndNil(FProcess);
  end;
end;

procedure TFrameGrabber.ReadOutput;
var
  Skipped: TMemoryStream;
begin
  if FProcess = nil then
    Exit;
  ReadAvailable(FProcess.Output, FOutput);
  Skipped := TMemoryStream.Create;
  try
    ReadAvailable(FProcess.Stderr, Skipped);
  finally
    Skipped.Free;
  end;
end;

procedure TFrameGrabber.Request(const FileName: string; Seconds: Double; MaxHeight: Integer);
begin
  if Busy then
  begin
    FPending := True;
    FPendingFile := FileName;
    FPendingTime := Seconds;
    FPendingHeight := MaxHeight;
    Exit;
  end;
  FPending := False;
  StartProcess(FileName, Seconds, MaxHeight);
end;

function TFrameGrabber.Busy: Boolean;
begin
  Result := (FProcess <> nil) and FProcess.Running;
end;

function TFrameGrabber.Poll(Picture: TPicture; out Failed: Boolean): Boolean;
var
  Bitmap: TBitmap;
begin
  Result := False;
  Failed := False;
  if FProcess = nil then
    Exit;
  ReadOutput;
  if FProcess.Running then
    Exit;
  ReadOutput;
  if FPending then
  begin
    { the picture of a time already left behind is not shown }
    FPending := False;
    StartProcess(FPendingFile, FPendingTime, FPendingHeight);
    Exit;
  end;
  FreeAndNil(FProcess);
  if FOutput.Size < 54 then
  begin
    Failed := True;
    Exit;
  end;
  FOutput.Position := 0;
  Bitmap := TBitmap.Create;
  try
    try
      Bitmap.LoadFromStream(FOutput);
      Picture.Assign(Bitmap);
      Result := True;
    except
      Failed := True;
    end;
  finally
    Bitmap.Free;
  end;
end;

{ TExportJob }

constructor TExportJob.Create;
begin
  inherited Create;
  FState := esIdle;
end;

destructor TExportJob.Destroy;
begin
  if (FProcess <> nil) and FProcess.Running then
    FProcess.Terminate(1);
  FProcess.Free;
  inherited Destroy;
end;

procedure TExportJob.Start(const Args: array of string; LengthSeconds: Double; const Target: string);
var
  Index: Integer;
begin
  FreeAndNil(FProcess);
  FState := esRunning;
  FLength := LengthSeconds;
  FDoneSeconds := 0;
  FSpeed := '';
  FLineBuffer := '';
  FErrorText := '';
  FTarget := Target;
  FStartTick := GetTickCount64;
  FProcess := NewProcess('ffmpeg');
  if FWorkDir <> '' then
    FProcess.CurrentDirectory := FWorkDir;
  for Index := 0 to High(Args) do
    FProcess.Parameters.Add(Args[Index]);
  try
    FProcess.Execute;
  except
    on E: Exception do
    begin
      FErrorText := E.Message;
      FState := esFailed;
      FreeAndNil(FProcess);
    end;
  end;
end;

procedure TExportJob.TakeLine(const Line: string);
var
  EqualPos: Integer;
  Key, Value: string;
  Micro: Int64;
begin
  EqualPos := Pos('=', Line);
  if EqualPos = 0 then
    Exit;
  Key := Trim(Copy(Line, 1, EqualPos - 1));
  Value := Trim(Copy(Line, EqualPos + 1, MaxInt));
  if (Key = 'out_time_us') or (Key = 'out_time_ms') then
  begin
    { both are microseconds in FFmpeg 7 }
    Micro := StrToInt64Def(Value, -1);
    if Micro >= 0 then
      FDoneSeconds := Micro / 1000000;
  end
  else if Key = 'speed' then
    FSpeed := Value;
end;

procedure TExportJob.ReadPipes;
var
  OutStream, ErrStream: TMemoryStream;
  Chunk: string;
  LinePos: Integer;
begin
  if FProcess = nil then
    Exit;
  OutStream := TMemoryStream.Create;
  ErrStream := TMemoryStream.Create;
  try
    ReadAvailable(FProcess.Output, OutStream);
    ReadAvailable(FProcess.Stderr, ErrStream);
    if OutStream.Size > 0 then
    begin
      SetLength(Chunk, OutStream.Size);
      Move(OutStream.Memory^, Chunk[1], OutStream.Size);
      FLineBuffer := FLineBuffer + Chunk;
      LinePos := Pos(#10, FLineBuffer);
      while LinePos > 0 do
      begin
        TakeLine(Copy(FLineBuffer, 1, LinePos - 1));
        Delete(FLineBuffer, 1, LinePos);
        LinePos := Pos(#10, FLineBuffer);
      end;
    end;
    if ErrStream.Size > 0 then
    begin
      SetLength(Chunk, ErrStream.Size);
      Move(ErrStream.Memory^, Chunk[1], ErrStream.Size);
      FErrorText := Copy(FErrorText + Chunk, 1, 4000);
    end;
  finally
    ErrStream.Free;
    OutStream.Free;
  end;
end;

procedure TExportJob.Poll;
begin
  if (FState <> esRunning) or (FProcess = nil) then
    Exit;
  ReadPipes;
  if FProcess.Running then
    Exit;
  ReadPipes;
  if FProcess.ExitStatus = 0 then
  begin
    FState := esDone;
    FDoneSeconds := FLength;
  end
  else
  begin
    FState := esFailed;
    FErrorText := Trim(FErrorText);
    if FErrorText = '' then
      FErrorText := 'ffmpeg ' + IntToStr(FProcess.ExitStatus);
  end;
  FreeAndNil(FProcess);
end;

procedure TExportJob.Cancel;
begin
  if (FState <> esRunning) or (FProcess = nil) then
    Exit;
  FProcess.Terminate(1);
  FreeAndNil(FProcess);
  FState := esCanceled;
  { an unfinished file is not a video: removed }
  if (FTarget <> '') and FileExists(FTarget) then
    DeleteFile(FTarget);
end;

function TExportJob.Fraction: Double;
begin
  if FLength <= 0 then
    Exit(0);
  Result := FDoneSeconds / FLength;
  if Result < 0 then
    Result := 0;
  if Result > 1 then
    Result := 1;
end;

function TExportJob.SecondsLeft: Double;
var
  Spent: Double;
begin
  Result := -1;
  Spent := (GetTickCount64 - FStartTick) / 1000;
  if (Fraction < 0.01) or (Spent < 2) then
    Exit;
  Result := Spent / Fraction - Spent;
end;

initialization
  PointFormat := DefaultFormatSettings;
  PointFormat.DecimalSeparator := '.';
  PointFormat.ThousandSeparator := #0;
end.
