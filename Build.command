#!/bin/bash
set -eu
cd "$(dirname "$0")"
bash Mac/build.sh
open -R "dist/VerseDeck Community.app"
