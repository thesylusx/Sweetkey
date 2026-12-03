#!/bin/bash

# Exit on error
set -e

echo "Downloading Bengali Dictionary..."
DICT_DIR="Shared"
DICT_FILE="$DICT_DIR/bangla_words.txt"
URL="https://raw.githubusercontent.com/Arifulmuntasir1/bangla-spellchecker/main/bangla_words.txt"

mkdir -p "$DICT_DIR"

if [ -f "$DICT_FILE" ]; then
    echo "Dictionary already exists. Skipping download."
else
    echo "Fetching from: $URL"
    curl -L -o "$DICT_FILE" "$URL"
    echo "Download complete! Size:"
    du -h "$DICT_FILE"
fi