#!/bin/sh
# Rebuilds every sprite, texture, icon and sound. Needs numpy, scipy, pillow and ffmpeg.
cd "$(dirname "$0")" || exit 1
PYTHON=${PYTHON:-python3}
"$PYTHON" characters.py ../assets/sprites && "$PYTHON" tiles.py ../assets/tiles && "$PYTHON" giant.py ../assets/tiles && "$PYTHON" icons.py ../assets/icons && "$PYTHON" audio.py ../assets/audio
