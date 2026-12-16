@echo off
rem WalkerCut26: drag video files onto this file. Each is saved next to the original as
rem <name>_480p.mp4: H.264 and AAC, height 480 (smaller videos keep their size).
rem Quality: -crf 28 (lower = better and bigger), speed: -preset veryfast.
setlocal
set "FFMPEG=%~dp0ffmpeg.exe"
if not exist "%FFMPEG%" (
  echo ffmpeg.exe is not next to this file: %~dp0
  pause
  exit /b 1
)
if "%~1"=="" (
  echo Drag one or more video files onto this file.
  pause
  exit /b 1
)
:next
if "%~1"=="" goto done
echo.
echo === %~nx1
"%FFMPEG%" -hide_banner -loglevel error -stats -i "%~1" -vf "scale=-2:'min(480,ih)'" -c:v libx264 -preset veryfast -crf 28 -pix_fmt yuv420p -c:a aac -b:a 96k -movflags +faststart "%~dpn1_480p.mp4"
if errorlevel 1 echo FAILED: %~nx1
shift
goto next
:done
echo.
echo Done.
pause
