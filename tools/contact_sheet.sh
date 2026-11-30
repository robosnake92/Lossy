#!/usr/bin/env bash
# Builds a contact sheet from PNG captures.
#   tools/contact_sheet.sh OUT.png IN1.png IN2.png ...
set -euo pipefail
out=${1:?output png}
shift
(( $# > 0 )) || { echo "no input images" >&2; exit 1; }
magick montage "$@" -geometry 640x360+6+6 -tile 3x -background '#0e1016' \
	-fill '#dce0e8' -label '%t' "$out"
echo "$out"
