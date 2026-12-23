#!/usr/bin/env bash
# Starts Drop Shot. Downloads Godot 4.8 into tools/godot the first time, if this PC has none.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

VERSION=4.8-stable
FILE=Godot_v${VERSION}_linux.x86_64
URL=https://github.com/godotengine/godot/releases/download/$VERSION
GODOT=${GODOT:-}

right_version() { [ -n "$1" ] && [[ "$("$1" --version 2>/dev/null)" == 4.8.* ]]; }

if [ -z "$GODOT" ]; then
	for try in "tools/godot/$FILE" "$(command -v godot || true)" "$HOME/.local/bin/godot"; do
		if right_version "$try"; then GODOT=$try; break; fi
	done
fi
if [ -z "$GODOT" ]; then
	if [ "$(uname -m)" != x86_64 ]; then
		echo "Please install Godot 4.8 for your computer, then run: GODOT=/path/to/godot ./play.sh"; exit 1
	fi
	for need in curl unzip sha512sum; do
		command -v $need >/dev/null || { echo "Please install '$need' first."; exit 1; }
	done
	echo "Getting Godot 4.8 (64 MB, only this once)..."
	mkdir -p tools/godot
	curl -fL --progress-bar -o "tools/godot/$FILE.zip" "$URL/$FILE.zip"
	curl -fsSL -o tools/godot/sums.txt "$URL/SHA512-SUMS.txt"
	(cd tools/godot && grep " $FILE.zip\$" sums.txt | sha512sum -c --quiet -) || { echo "The download is damaged. Please try again."; rm -f "tools/godot/$FILE.zip"; exit 1; }
	unzip -q -o "tools/godot/$FILE.zip" -d tools/godot
	rm "tools/godot/$FILE.zip" tools/godot/sums.txt
	chmod +x "tools/godot/$FILE"
	GODOT=tools/godot/$FILE
fi
if [ ! -d .godot/imported ]; then
	echo "Preparing the game (only this once)..."
	"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
fi
exec "$GODOT" --path . "$@"
