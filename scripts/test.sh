#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/require-xcode.sh

swift test "$@"
