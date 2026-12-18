#!/bin/zsh
# Runs the headless converter across the main routes. Usage: scripts/smoke-test.sh ["caminho/Orange Circle.app"]
# Set ORANGE_FFMPEG=/path/to/ffmpeg to test media routes with a specific binary.
# Os grupos rodam ao mesmo tempo, cada um na sua pasta de saída.
APP=${1:-"build/Orange Circle.app"}
BIN="$APP/Contents/MacOS/OrangeCircle"
cd "$(dirname "$0")/.."
[ -x "$BIN" ] || { echo "compile antes: scripts/build.sh"; exit 1; }
[ -f fixtures/sample.png ] || scripts/make-fixtures.sh
rm -rf fixtures/out && mkdir -p fixtures/out
run() { # run <file> <ext>
  if out=$("$BIN" --convert "fixtures/$1" "$2" $OUT 2>&1); then echo "ok    $1 → $2: $(basename "$(echo "$out" | head -1)")";
  else echo "FAIL  $1 → $2: $out"; fi
}
tool() { # tool <id> <files...>
  if out=$("$BIN" --tool "$@" --out $OUT 2>&1); then echo "ok    tool $1: $(basename "$(echo "$out" | head -1)")";
  else echo "FAIL  tool $1: $out"; fi
}
back() { # back <resultado de um teste anterior> <ext>
  if "$BIN" --convert "$OUT/$1" "$2" $OUT >/dev/null 2>&1; then echo "ok    $1 → $2"; else echo "FAIL  $1 → $2"; fi
}
geral() {
  run sample.png jpg; run sample.png webp; run sample.png heic; run sample.png tiff; run sample.png bmp; run sample.png pdf; run sample.jpg png; run sample.png avif
  run sample.md docx; run sample.md pdf; run sample.md html; run sample.md epub; run sample.txt rtf; run sample.md txt
  run sample.csv xlsx; run sample.csv ods; run sample.csv tsv; run sample.csv pdf
  run sample.srt vtt; run sample.srt txt
  run sample.zip tar; run sample.zip extract; run sample.txt zip; run sample.txt gz
  back sample.docx md; back sample.xlsx csv; back sample.ods csv; back sample.epub txt; back sample.pdf png; back "sample 2.pdf" docx
  tool compress fixtures/sample.jpg; tool metadata fixtures/sample.jpg; tool edit fixtures/sample.png; tool background fixtures/sample.png; tool crop fixtures/sample.png
  tool rotate fixtures/sample.png; tool createpdf fixtures/sample.png fixtures/sample.jpg; tool collage fixtures/sample.png fixtures/sample.jpg; tool merge $OUT/sample.pdf "$OUT/sample 2.pdf"
  tool watermark fixtures/sample.png --set watermarkPath=$PWD/fixtures/sample.jpg
  PHOTO="/Library/User Pictures/Animals/Parrot.heic"; [ -f "$PHOTO" ] && tool cutout "$PHOTO"
}
midia() {
  [ -f fixtures/sample.wav ] || return
  run sample.wav mp3; run sample.wav flac; run sample.wav ogg; run sample.wav opus; run sample.wav m4a
  run sample.mp4 mov; run h264.mp4 mov; run sample.mp4 webm; run sample.mp4 gif; run sample.mp4 mp3
  tool social fixtures/sample.mp4; tool trim fixtures/sample.mp4; tool compress fixtures/sample.mp4; tool snapshot fixtures/sample.mp4; tool mute fixtures/sample.mp4; tool normalize fixtures/sample.wav
  tool sheet fixtures/sample.mp4; tool proxy fixtures/sample.mp4; tool watermark fixtures/sample.mp4 --set watermarkPath=$PWD/fixtures/sample.jpg
}
legenda() { # fala gerada pelo macOS; confere uma palavra do texto. Sem voz em português ou sem Whisper, não roda.
  VOICE=$(say -v '?' | grep pt_BR | head -1 | sed 's/  *pt_BR.*//')
  [ -n "$VOICE" ] && { [ -x ~/.local/bin/mlx_whisper ] || command -v whisper-cli >/dev/null } || { echo "pulei legenda: falta a voz ou o Whisper"; return }
  say -v "$VOICE" -o $OUT/fala.aiff "Hoje nós vamos gravar um apartamento."
  tool captions $OUT/fala.aiff
  if grep -qi "apartamento" $OUT/*.srt 2>/dev/null; then echo "ok    legenda tem o texto falado"; else echo "FAIL  legenda sem o texto falado"; fi
}
nativo() { # só com o macOS, sem ffmpeg
  [ -f fixtures/h264.mp4 ] || return
  export ORANGE_NO_FFMPEG=1
  run h264.mp4 mov; run sample.mp4 mov; run h264.mov mp4; run sample.wav m4a; run sample.wav aiff; run sample.wav flac; run sample.m4a wav
}
janelas() { # cada ferramenta precisa mostrar os ajustes (o erro da 1.1.0 escondia todos)
  if out=$("$BIN" --check-windows 2>&1); then echo "ok    janelas: $(echo "$out" | tail -1)";
  else echo "$out" | grep FAIL | sed 's/^/      /'; echo "FAIL  janelas: $(echo "$out" | tail -1)"; fi
}
GROUPS_=(geral midia legenda nativo janelas)
for G in $GROUPS_; do mkdir -p fixtures/out/$G; ( OUT=fixtures/out/$G; $G ) > fixtures/out/$G.log 2>&1 & done
wait
LOGS=(fixtures/out/${^GROUPS_}.log)
cat $LOGS
pass=$(cat $LOGS | grep -c '^ok'); fail=$(cat $LOGS | grep -c '^FAIL')
echo "passed: $pass  failed: $fail"
[ $fail -eq 0 ] && [ $pass -gt 0 ]
