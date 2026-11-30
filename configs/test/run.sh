#!/bin/bash
# Runs the tests that need no extra software: structure and commands for both
# products. test/support.sh needs the apps installed and runs in a container.

set -euo pipefail

test_dir="$(dirname -- "$(readlink -f -- "$0")")"

"$test_dir/structure.sh"
"$test_dir/commands.sh" omakub
"$test_dir/commands.sh" omadeb
