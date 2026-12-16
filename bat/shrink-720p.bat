@echo off
rem WalkerCut26: shrinks videos to height 720 (H.264 and AAC); each result is saved next to the
rem original as <name>_720p.mp4. Smaller videos keep their size.
rem   shrink-720p.bat "C:\path\video.mp4" ["D:\other.avi" ...]
rem Also: drag files onto this file, or start it without parameters and paste the path
rem (Shift + right click on a file in Explorer: "Copy as path").
rem Quality: -crf 26 (lower = better and bigger), speed: -preset veryfast.
setlocal
set "FFMPEG=%~dp0ffmpeg.exe"
if not exist "%FFMPEG%" (
  echo ffmpeg.exe is not next to this file: %~dp0
  pause
  exit /b 1
)
if not "%~1"=="" goto next
echo Video file (paste the path, Enter):
set "INPUT="
set /p "INPUT=> "
if not defined INPUT exit /b 1
set "INPUT=%INPUT:"=%"
call :shrink "%INPUT%"
goto done
:next
if "%~1"=="" goto done
call :shrink "%~1"
shift
goto next
:done
echo.
echo Done.
pause
exit /b 0

:shrink
echo.
echo === %~nx1
if not exist "%~1" (
  echo No such file: %~1
  exit /b 1
)
"%FFMPEG%" -hide_banner -loglevel error -stats -i "%~1" -vf "scale=-2:'min(720,ih)'" -c:v libx264 -preset veryfast -crf 26 -pix_fmt yuv420p -c:a aac -b:a 96k -movflags +faststart "%~dpn1_720p.mp4"
if errorlevel 1 echo FAILED: %~nx1
exit /b 0
