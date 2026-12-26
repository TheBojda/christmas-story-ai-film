#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

ASSETS="$(cd "$(dirname "$0")/../assets" && pwd)"
DIR="$ASSETS/last_part"
OUTPUT="$ASSETS/cs_ending.mp4"
VOICE_VOLUME="${VOICE_VOLUME:-2.0}"
MUSIC_VOLUME="${MUSIC_VOLUME:-0.06}"
MUSIC="${MUSIC:-$ASSETS/intro/grand_project-carol-of-the-bells_59sec-263250.mp3}"
CREDITS_DURATION="${CREDITS_DURATION:-13}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# Normalize speech and add natural pauses, rounded to video frames.
make_screen() {
  local image=$1 output=$2 lead=$3 tail=$4 fadeout=$5
  shift 5
  local f n=0 duration fade_start
  local -a parts=()
  silence() {
    ffmpeg -v error -y -f lavfi -i anullsrc=r=48000:cl=stereo -t "$1" -c:a pcm_s16le "$TMP/part$n.wav"
    parts+=("$TMP/part$n.wav"); n=$((n+1))
  }
  silence "$lead"
  while (($#)); do
    f=$1; shift
    ffmpeg -v error -y -i "$DIR/$f" -ar 48000 -ac 2 -c:a pcm_s16le "$TMP/part$n.wav"
    parts+=("$TMP/part$n.wav"); n=$((n+1))
    if (($#)); then silence "$1"; shift; fi
  done
  silence "$tail"
  printf "file '%s'\n" "${parts[@]}" > "$TMP/audio.txt"
  ffmpeg -v error -y -f concat -safe 0 -i "$TMP/audio.txt" -c:a pcm_s16le "$TMP/speech.wav"
  duration=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$TMP/speech.wav" | awk '{printf "%.6f", int($1*30+0.999999)/30}')
  fade_start=$(awk -v d="$duration" -v f="$fadeout" 'BEGIN{printf "%.6f",d-f}')
  echo "$image: ${duration}s"
  ffmpeg -v error -y -loop 1 -framerate 30 -i "$DIR/$image" -i "$TMP/speech.wav" \
    -vf "scale=1920:1080,setsar=1,format=yuv420p,fade=t=in:st=0:d=1.5,fade=t=out:st=$fade_start:d=$fadeout" \
    -af "apad" -t "$duration" -c:v libx264 -preset medium -crf 18 -c:a pcm_s16le "$output"
}

make_screen screen01.png "$TMP/screen1.mkv" 1.5 1.5 1.5 lp_01a.mp3 0.5 lp_01b.mp3
make_screen screen02.png "$TMP/screen2.mkv" 1.5 5 4 lp_02a.mp3 0.5 lp_02b.mp3 0.7 lp_02c.mp3
CREDITS_FADE_START=$(awk -v d="$CREDITS_DURATION" 'BEGIN{if(d<6) exit 1; printf "%.6f",d-4}')
ffmpeg -v error -y -loop 1 -framerate 30 -i "$DIR/cs_ending.png" \
  -f lavfi -i anullsrc=r=48000:cl=stereo \
  -vf "scale=1920:1080,setsar=1,format=yuv420p,fade=t=in:st=0:d=1.5,fade=t=out:st=$CREDITS_FADE_START:d=4" \
  -t "$CREDITS_DURATION" -c:v libx264 -preset medium -crf 18 -c:a pcm_s16le "$TMP/credits.mkv"
printf "file '%s'\n" "$TMP/screen1.mkv" "$TMP/screen2.mkv" "$TMP/credits.mkv" > "$TMP/video.txt"
ffmpeg -v error -y -f concat -safe 0 -i "$TMP/video.txt" -c copy "$TMP/ending.mkv"
DURATION=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$TMP/ending.mkv")
FADE_START=$(awk -v d="$DURATION" 'BEGIN{printf "%.6f",d-4}')
if [[ -f "$MUSIC" && "$MUSIC_VOLUME" != 0 ]]; then
  ffmpeg -y -i "$TMP/ending.mkv" -stream_loop -1 -i "$MUSIC" \
    -filter_complex "[0:a]volume=$VOICE_VOLUME[voice];[1:a]volume=$MUSIC_VOLUME,apad,atrim=duration=$DURATION,afade=t=in:st=0:d=2,afade=t=out:st=$FADE_START:d=4[music];[voice][music]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.95:level=0:latency=1[a]" \
    -map 0:v -map '[a]' -c:v copy -c:a aac -b:a 192k -ar 48000 -movflags +faststart -t "$DURATION" "$OUTPUT"
else
  ffmpeg -y -i "$TMP/ending.mkv" -map 0:v -map 0:a -c:v copy \
    -af "volume=$VOICE_VOLUME,alimiter=limit=0.95:level=0:latency=1" -c:a aac -b:a 192k -ar 48000 -movflags +faststart "$OUTPUT"
fi
echo "Created: $OUTPUT (${DURATION}s)"
