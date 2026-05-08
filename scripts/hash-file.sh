#!/bin/bash
# Calculate MD5 hash of a file (cross-platform: macOS + Linux)
# Usage: bash hash-file.sh <filepath>
# Output: 32-char hex MD5 hash

if [ -z "$1" ]; then
  echo "Usage: hash-file.sh <filepath>" >&2
  exit 1
fi

if [ ! -f "$1" ]; then
  echo "File not found: $1" >&2
  exit 1
fi

# macOS uses md5 -q, Linux uses md5sum
md5 -q "$1" 2>/dev/null || md5sum "$1" | cut -d' ' -f1
