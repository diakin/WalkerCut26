{ WalkerCut26: the texts of the window in Russian and English.

  Every text has a name (TTextName); Tr gives it in the current language. }
unit wclang;

{$mode objfpc}{$H+}

interface

type
  TLanguage = (langRussian, langEnglish);

  TTextName = (
    txtTitle, txtOpen, txtOpenHint, txtExport, txtCancel, txtLanguage,
    txtNoFile, txtFileInfo, txtDuration, txtVideo, txtAudio, txtSize, txtBitRate, txtContainer,
    txtStart, txtEnd, txtSetStart, txtSetEnd, txtPieceLength, txtWholeFile,
    txtModeGroup, txtModeFast, txtModeAccurate, txtModeFastNote, txtModeAccurateNote,
    txtHeight, txtHeightKeep, txtQuality, txtQualityNote, txtSpeed,
    txtOutput, txtBrowse, txtExportDone, txtExportFailed, txtExportCanceled,
    txtProgress, txtRemaining, txtNoTools, txtProbeFailed, txtBadTime, txtBadRange,
    txtOverwrite, txtSameFile, txtVideoFiles, txtAllFiles, txtKeysHelp, txtBusy,
    txtPreviewFailed, txtCut,
    txtPieces, txtAddPiece, txtReplacePiece, txtDeletePiece, txtMoveUp, txtMoveDown, txtClearPieces,
    txtOpenList, txtSaveList, txtJoin, txtColFile, txtColLength, txtTotal, txtListFiles,
    txtListMissing, txtListFailed, txtNoPieces, txtIncompatible, txtJoined, txtJoinTitle,
    txtSelectPiece, txtStep, txtClearAsk, txtJoinDone, txtKeysHelpList, txtNoSound,
    txtPlay, txtPause, txtPlayPiece, txtNoVlc, txtPlayFailed,
    txtTargetSize, txtTargetNote, txtTargetLow, txtTargetBad, txtBatch, txtBatchHint, txtBatchTitle,
    txtBatchNone, txtBatchAsk, txtBatchDone, txtBatchFailed, txtBatchUnreadable, txtSettingsCrf,
    txtSettingsSize, txtBatchFile
  );

var
  CurrentLanguage: TLanguage = langRussian;

function Tr(Name: TTextName): string;

implementation

const
  Texts: array[TTextName, TLanguage] of string = (
    ('WalkerCut26', 'WalkerCut26'),
    ('Открыть…', 'Open…'),
    ('Открыть видеофайл', 'Open a video file'),
    ('Экспорт', 'Export'),
    ('Отмена', 'Cancel'),
    ('Язык', 'Language'),
    ('Файл не открыт', 'No file open'),
    ('О файле', 'File'),
    ('Длительность', 'Duration'),
    ('Видео', 'Video'),
    ('Звук', 'Audio'),
    ('Размер файла', 'File size'),
    ('Битрейт', 'Bit rate'),
    ('Формат', 'Format'),
    ('Начало', 'Start'),
    ('Конец', 'End'),
    ('Начало здесь [I]', 'Start here [I]'),
    ('Конец здесь [O]', 'End here [O]'),
    ('Длина куска', 'Piece length'),
    ('Весь файл', 'Whole file'),
    ('Как резать', 'Cutting'),
    ('Быстро, без перекодирования', 'Fast, no re-encoding'),
    ('Точно, с перекодированием', 'Exact, re-encoded'),
    ('Начало сдвинется к ближайшему ключевому кадру (до нескольких секунд раньше); размер и качество как в исходном файле.',
     'The start moves to the nearest key frame (up to a few seconds earlier); size and quality as in the source.'),
    ('Кадр в кадр, но дольше: видео кодируется заново. Высота, качество и скорость - ниже.',
     'Frame-exact but slower: the video is encoded again. Height, quality and speed are below.'),
    ('Высота кадра', 'Frame height'),
    ('как в исходном', 'as in the source'),
    ('Качество (CRF)', 'Quality (CRF)'),
    ('меньше — лучше и больше файл', 'lower = better and a bigger file'),
    ('Скорость', 'Speed'),
    ('Файл результата', 'Output file'),
    ('…', '…'),
    ('Готово: %s', 'Done: %s'),
    ('Ошибка экспорта: %s', 'Export failed: %s'),
    ('Экспорт отменён', 'Export canceled'),
    ('%d %%', '%d %%'),
    ('скорость %s, осталось %s', 'speed %s, %s left'),
    ('Не найдены ffmpeg и ffprobe: положите ffmpeg.exe и ffprobe.exe рядом с WalkerCut26.exe.',
     'ffmpeg and ffprobe not found: put ffmpeg.exe and ffprobe.exe next to WalkerCut26.exe.'),
    ('Не удалось прочитать файл: %s', 'Cannot read the file: %s'),
    ('Время записывается так: 1:23:45.678, 23:45 или 95.5', 'Time is written as 1:23:45.678, 23:45 or 95.5'),
    ('Конец должен быть позже начала и не дальше конца файла', 'The end must be after the start and within the file'),
    ('Файл %s уже есть. Заменить?', 'The file %s exists. Replace it?'),
    ('Файл результата совпадает с исходным', 'The output file is the source file'),
    ('Видео', 'Video'),
    ('Все файлы', 'All files'),
    ('пробел — пуск и пауза, ←→ — секунда, Shift — 10 секунд, Ctrl — кадр, I и O — начало и конец',
     'Space: play and pause, Left and Right: a second, Shift: 10 seconds, Ctrl: a frame, I and O: start and end'),
    ('Идёт экспорт', 'Exporting'),
    ('Кадр не получен', 'No frame'),
    ('вырезка', 'cut'),
    ('Куски для склейки', 'Pieces to join'),
    ('Добавить [A]', 'Add [A]'),
    ('Заменить', 'Replace'),
    ('Удалить', 'Delete'),
    ('Выше', 'Up'),
    ('Ниже', 'Down'),
    ('Очистить', 'Clear'),
    ('Открыть список…', 'Open list…'),
    ('Сохранить список…', 'Save list…'),
    ('Склеить…', 'Join…'),
    ('Файл', 'File'),
    ('Длина', 'Length'),
    ('кусков: %d, всего %s', 'pieces: %d, total %s'),
    ('Список кусков WalkerCut26', 'WalkerCut26 piece list'),
    ('Не найдены или не читаются файлы, их куски пропущены:%s', 'Files not found or unreadable, their pieces are left out:%s'),
    ('Не удалось прочитать список: %s', 'Cannot read the list: %s'),
    ('Список пуст: добавьте куски кнопкой «Добавить» или клавишей A.', 'The list is empty: add pieces with Add or the A key.'),
    ('Без перекодирования склеиваются только куски с одинаковыми кодеками, размером кадра и звуком. Различаются:%s%s%sСклеить с перекодированием?',
     'Without re-encoding only pieces with the same codecs, frame size and sound can be joined. These differ:%s%s%sJoin with re-encoding?'),
    ('склейка', 'joined'),
    ('Склеить в файл', 'Join into a file'),
    ('Выберите кусок в списке', 'Select a piece in the list'),
    ('шаг %d из %d', 'step %d of %d'),
    ('Очистить список кусков?', 'Clear the list of pieces?'),
    ('Склеено: %s', 'Joined: %s'),
    ('A — добавить кусок в список, Delete — удалить выбранный', 'A: add the piece to the list, Delete: remove the selected one'),
    ('без звука', 'no sound'),
    ('Пуск [пробел]', 'Play [Space]'),
    ('Пауза [пробел]', 'Pause [Space]'),
    ('Играть кусок', 'Play piece'),
    ('Не найден VLC: проигрывание недоступно (нужна папка vlc с libvlc.dll рядом с WalkerCut26.exe).%s%s',
     'VLC not found: no playback (the folder vlc with libvlc.dll must be next to WalkerCut26.exe).%s%s'),
    ('VLC не смог проиграть файл: %s', 'VLC cannot play the file: %s'),
    ('Уложить в размер, МБ:', 'Fit into size, MB:'),
    ('видео %d кбит/с, два прохода', 'video %d kbit/s, two passes'),
    ('На %s видео в %d МБ остаётся %d кбит/с — качество будет низким. Продолжить?',
     'For %s of video %d MB leave %d kbit/s: the quality will be low. Go on?'),
    ('Укажите размер в мегабайтах: целое число больше нуля.', 'Give the size in megabytes: a whole number above zero.'),
    ('Пакет…', 'Batch…'),
    ('Перекодировать все видео одной папки с настройками справа', 'Re-encode all the videos of a folder with the settings on the right'),
    ('Папка с видео для пакетной обработки', 'The folder of videos for the batch'),
    ('В папке нет видеофайлов, которые можно прочитать: %s', 'No readable video files in the folder: %s'),
    ('Перекодировать %d файлов из папки%s%s%sНастройки: %s.%sРезультаты будут в папке%s%s%sИсходные файлы не меняются.',
     'Re-encode %d files of the folder%s%s%sSettings: %s.%sThe results go into the folder%s%s%sThe source files are not changed.'),
    ('Готово: %d из %d файлов в %s', 'Done: %d of %d files in %s'),
    ('Не удалось обработать:%s', 'Could not be processed:%s'),
    ('Не читаются и пропущены:%s', 'Unreadable and left out:%s'),
    ('высота %s, качество CRF %d, скорость %s', 'height %s, quality CRF %d, speed %s'),
    ('высота %s, %d МБ на файл (два прохода), скорость %s', 'height %s, %d MB a file (two passes), speed %s'),
    ('файл %s', 'file %s')
  );

function Tr(Name: TTextName): string;
begin
  Result := Texts[Name, CurrentLanguage];
end;

end.
