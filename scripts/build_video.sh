#!/usr/bin/env bash

set -euo pipefail
export LC_ALL=C

DRY_RUN=0
if [[ ${1:-} == --dry-run ]]; then
    DRY_RUN=1
    shift
fi

MD_FILE="${1:-storyboard.md}"
OUTPUT="${2:-output.mp4}"

MD_FILE="$(realpath "$MD_FILE")"
OUTPUT="$(realpath -m "$OUTPUT")"
BASE_DIR="$(dirname "$MD_FILE")"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

WIDTH=1920
HEIGHT=1080
FPS=30

# Background music settings (relative to storyboard.md)
MUSIC_PART1="$BASE_DIR/assets/bg_music/part1.mp3"
MUSIC_PART2="$BASE_DIR/assets/bg_music/part2.mp3"
MUSIC_VOLUME="${MUSIC_VOLUME:-0.12}"
MUSIC_CROSSFADE=4

for MUSIC in "$MUSIC_PART1" "$MUSIC_PART2"; do
    if [[ ! -f "$MUSIC" ]]; then
        echo "Missing background music: $MUSIC" >&2
        exit 1
    fi
done

mapfile -t VIDEOS < <(
    sed -nE 's/^[[:space:]]*!\[video\]\(([^)]+)\).*/\1/p' "$MD_FILE"
)

if [ "${#VIDEOS[@]}" -eq 0 ]; then
    echo "No videos found in $MD_FILE"
    exit 1
fi

# Append the pre-rendered ending unless it is already the last storyboard entry.
ENDING="assets/cs_ending.mp4"
ENDING_PATH="$BASE_DIR/$ENDING"
if [[ ! -f "$ENDING_PATH" ]]; then
    echo "Missing ending video: $ENDING_PATH" >&2
    exit 1
fi
for INDEX in "${!VIDEOS[@]}"; do
    VIDEO="${VIDEOS[$INDEX]}"
    [[ "$VIDEO" = /* ]] || VIDEO="$BASE_DIR/$VIDEO"
    if [[ "$(realpath -m "$VIDEO")" == "$(realpath "$ENDING_PATH")" ]]; then
        unset 'VIDEOS[INDEX]'
    fi
done
VIDEOS=("${VIDEOS[@]}" "$ENDING")
echo "Ending video: $ENDING_PATH (last clip)"

LIST_FILE="$TMP_DIR/concat.txt"
touch "$LIST_FILE"

MUSIC_START_INDEX=-1
MUSIC_END_INDEX=-1
INPUTS=()
DURATIONS=()

# Preflight: inspect every input before starting any encoding.
for INDEX in "${!VIDEOS[@]}"; do
    VIDEO="${VIDEOS[$INDEX]}"
    if [[ "$VIDEO" = /* ]]; then
        INPUT="$VIDEO"
    else
        INPUT="$BASE_DIR/$VIDEO"
    fi
    if [[ ! -f "$INPUT" ]]; then
        echo "Missing video: $INPUT" >&2
        exit 1
    fi
    INPUTS+=("$INPUT")
    DURATIONS+=("$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$INPUT")")
    case "$(basename "$VIDEO")" in
        scene1.mp4) MUSIC_START_INDEX=$INDEX ;;
        scene50.mp4) MUSIC_END_INDEX=$INDEX ;;
    esac
done

if (( MUSIC_START_INDEX < 0 || MUSIC_END_INDEX < MUSIC_START_INDEX )); then
    echo "Cannot locate scene1.mp4 and scene50.mp4 in storyboard order" >&2
    exit 1
fi

calculate_timing() {
    printf '%s\n' "$@" | awk -v first="$MUSIC_START_INDEX" -v last="$MUSIC_END_INDEX" '
        $0 !~ /^[0-9]+([.][0-9]+)?$/ { bad=1; next }
        NR-1 < first { start += $1 }
        NR-1 >= first && NR-1 <= last { duration += $1 }
        END { if (bad || duration<=0) exit 1; printf "%.0f %.6f\n", start*1000, duration }
    '
}

TIMING=$(calculate_timing "${DURATIONS[@]}")
read -r MUSIC_DELAY_MS MUSIC_DURATION <<< "$TIMING"
echo "=== Music timing (before encoding) ==="
echo "Music start index: $MUSIC_START_INDEX (zero-based)"
echo "Music start file: ${VIDEOS[$MUSIC_START_INDEX]}"
echo "Music end index: $MUSIC_END_INDEX (zero-based)"
echo "Music end file: ${VIDEOS[$MUSIC_END_INDEX]}"
echo "Music starts at: ${MUSIC_DELAY_MS} ms"
echo "Music duration: ${MUSIC_DURATION} s"
echo "Videos before music:"
for ((i=0; i<MUSIC_START_INDEX; i++)); do
    printf '  [%d] %s (%s s)\n' "$i" "${VIDEOS[$i]}" "${DURATIONS[$i]}"
done
echo "======================================"
if (( DRY_RUN )); then exit 0; fi

NORMALIZED_DURATIONS=()
for INDEX in "${!VIDEOS[@]}"; do
    VIDEO="${VIDEOS[$INDEX]}"
    INPUT="${INPUTS[$INDEX]}"
    NORMALIZED="$TMP_DIR/scene_$(printf '%04d' "$INDEX").mp4"

    echo "Processing: $VIDEO"

    ffmpeg -y -hide_banner -loglevel error \
        -i "$INPUT" \
        -vf "scale=${WIDTH}:${HEIGHT}:force_original_aspect_ratio=decrease,pad=${WIDTH}:${HEIGHT}:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=${FPS}" \
        -c:v libx264 \
        -preset fast \
        -crf 18 \
        -pix_fmt yuv420p \
        -c:a aac \
        -b:a 192k \
        -ar 48000 \
        -ac 2 \
        "$NORMALIZED"

    NORMALIZED_DURATIONS+=("$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$NORMALIZED")")
    echo "file '$NORMALIZED'" >> "$LIST_FILE"
done

echo "Merging ${#VIDEOS[@]} videos..."
MERGED="$TMP_DIR/merged.mp4"

ffmpeg -y -hide_banner -loglevel error \
    -f concat \
    -safe 0 \
    -i "$LIST_FILE" \
    -c copy \
    -movflags +faststart \
    "$MERGED"

# Recalculate from normalized clips, which are the actual concat inputs.
TIMING=$(calculate_timing "${NORMALIZED_DURATIONS[@]}")
read -r MUSIC_DELAY_MS MUSIC_DURATION <<< "$TIMING"
MUSIC_FADE_START=$(LC_ALL=C awk -v d="$MUSIC_DURATION" 'BEGIN {printf "%.6f", (d>2?d-2:0)}')
echo "Music starts at ${MUSIC_DELAY_MS} ms; duration: ${MUSIC_DURATION} s"

echo "Joining background music..."
SOUNDTRACK="$TMP_DIR/soundtrack.wav"

ffmpeg -y -hide_banner -loglevel error \
    -i "$MUSIC_PART1" \
    -i "$MUSIC_PART2" \
    -filter_complex "[0:a]aresample=48000,aformat=channel_layouts=stereo[m1];[1:a]aresample=48000,aformat=channel_layouts=stereo[m2];[m1][m2]acrossfade=d=${MUSIC_CROSSFADE}:c1=tri:c2=tri[music]" \
    -map "[music]" \
    -c:a pcm_s24le \
    "$SOUNDTRACK"

echo "Mixing background music (volume: $MUSIC_VOLUME)..."

ffmpeg -y -hide_banner -loglevel error \
    -i "$MERGED" \
    -i "$SOUNDTRACK" \
    -filter_complex "[1:a]volume=${MUSIC_VOLUME},apad,atrim=duration=${MUSIC_DURATION},afade=t=out:st=${MUSIC_FADE_START}:d=2,adelay=${MUSIC_DELAY_MS}:all=1[music];[0:a][music]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.98:level=0:latency=1[a]" \
    -map 0:v:0 \
    -map "[a]" \
    -c:v copy \
    -c:a aac \
    -b:a 320k \
    -ar 48000 \
    -ac 2 \
    -movflags +faststart \
    "$OUTPUT"

echo "Done: $OUTPUT"
