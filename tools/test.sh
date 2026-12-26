#!/usr/bin/env bash
# Native tests of the rules and screens, then the real wasm build (int is 32 bits there).
set -euo pipefail # one thread: the solver keeps its list in one place
cd "$(dirname "$0")/.."
ODIN="${ODIN:-odin}"
"$ODIN" test odin -o:speed -define:ODIN_TEST_THREADS=1 -vet-unused -vet-shadowing
tools/build.sh
