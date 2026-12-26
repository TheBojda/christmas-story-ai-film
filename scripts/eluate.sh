#!/bin/bash

set -euo pipefail

ELUATE="$HOME/eluate-env/bin/eluate"

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 <video.mp4>"
    exit 1
fi

INPUT="$1"

if [ ! -f "$INPUT" ]; then
    echo "Error: File not found: $INPUT"
    exit 1
fi

if [ ! -x "$ELUATE" ]; then
    echo "Error: ELUATE not found: $ELUATE"
    exit 1
fi

OUTPUT="${INPUT%.*}-clean.mp4"

echo "Removing background music..."
echo "Input:  $INPUT"
echo "Output: $OUTPUT"

"$ELUATE" "$INPUT" \
    --device cpu \
    -o "$OUTPUT"

echo "Done: $OUTPUT"