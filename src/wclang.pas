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
    txtPreviewFailed, txtCut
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
    ('←→ — секунда, Shift — 10 секунд, Ctrl — кадр, I и O — начало и конец',
     'Left and Right: a second, Shift: 10 seconds, Ctrl: a frame, I and O: start and end'),
    ('Идёт экспорт', 'Exporting'),
    ('Кадр не получен', 'No frame'),
    ('вырезка', 'cut')
  );

function Tr(Name: TTextName): string;
begin
  Result := Texts[Name, CurrentLanguage];
end;

end.
