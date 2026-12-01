#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/developer-dir.sh

swift test "$@"
