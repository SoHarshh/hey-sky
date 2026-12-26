#!/bin/sh
# Double-click to build Sky from the source in this folder and install it, or
# update the one you have. It never downloads. install.sh says what an update
# does; in Terminal, "sh install.sh --dry-run" shows it and changes nothing.
cd "$(dirname "$0")" && SKY_SOURCE=$PWD sh install.sh "$@"
