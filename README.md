# WalkerCut26

Лёгкий видеоредактор для Windows 7 и новее (и Linux): резать, склеивать, уменьшать и
перекодировать видео. Без эффектов, переходов и титров. Окно — Lazarus (Free Pascal), работа с
видео — FFmpeg отдельным процессом, поэтому при экспорте окно не замирает.
Интерфейс — на русском и английском.

A light video editor for Windows 7 and newer (and Linux): cut, join, shrink and re-encode videos.

План — `PLAN.md`.

## Сейчас (этап 0)

Выпуск `WalkerCut26-ffmpeg-win64.zip`:

| Файл | Что |
|---|---|
| `ffmpeg.exe`, `ffprobe.exe` | FFmpeg для Windows 64 бит, собранный для Windows 7 (`tools/build_ffmpeg.sh`) |
| `shrink-480p.bat`, `shrink-720p.bat` | уменьшают видео: рядом появится `<имя>_480p.mp4` или `<имя>_720p.mp4` (H.264 и AAC) |
| `SOURCES.txt`, `LICENSE-*.txt` | версии и лицензии FFmpeg и x264 |

Как запустить:

- **параметром в командной строке**: `shrink-480p.bat "C:\Видео\файл.mp4"` (можно несколько файлов);
- **без параметров** (двойной щелчок): bat-файл спросит путь — в проводнике Shift + правая кнопка на
  файле → «Копировать как путь», затем вставить в окно (правая кнопка мыши) и Enter;
- **через меню «Отправить»**: Win + R → `shell:sendto` → Enter, в открывшуюся папку положить ярлык
  на `shrink-480p.bat`; потом правая кнопка на видео → «Отправить» → `shrink-480p.bat`;
- перетащить видеофайлы на bat-файл.

Если видео меньше выбранной высоты, его размер кадра не меняется. Качество задаёт `-crf` в
bat-файле (меньше — лучше и больше), скорость — `-preset veryfast`.

## Сборка

Workflow `build` (`.github/workflows/build.yml`) в публичном репозитории: `tools/build_ffmpeg.sh`
(MinGW-w64 на Ubuntu, статически, x264, без Media Foundation и UCRT), выпуск — `[release]` в
сообщении коммита или ручной запуск с `release=true`.

Проверка совместимости с Windows 7: `ffmpeg.exe` берёт из Windows только `KERNEL32`, `msvcrt`,
`bcrypt`, `ole32`, `OLEAUT32`, `USER32`, `GDI32`, `SHELL32`, `SHLWAPI`, `WS2_32`, `AVICAP32` и
ни одной функции, появившейся после Windows 7 (проверяется в workflow, `tools/check_win7.sh`).

## Лицензия

WalkerCut26 — свободная программа под GNU LGPL версии 2.1 или (по вашему выбору) любой более
поздней (`LICENSE`). `ffmpeg.exe` и `ffprobe.exe` — отдельные программы под GNU GPL 3 (FFmpeg с
x264); исходники — по ссылкам в `SOURCES.txt`.
Copyright (C) 2026 diakin (https://github.com/diakin).
