#!/bin/bash
set -eu
cd "$(dirname "$0")"
unset BLOOD_BOT_PORT
export BLOOD_BOT_CLOUD=1
if [[ $(uname -s) == Linux ]]; then
  exec "$PWD/build/linux/bin/BloodBot"
fi
export BLOOD_BOT_ASSETS="$PWD/build/Blood Bot.app/Contents/Resources"
exec "$PWD/build/Blood Bot.app/Contents/MacOS/BloodBot"
