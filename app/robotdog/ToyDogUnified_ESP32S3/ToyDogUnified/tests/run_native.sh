#!/usr/bin/env bash
set -euo pipefail
PROJECT_ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
TEST_BUILD=$(mktemp -d)
trap 'rm -rf "$TEST_BUILD"' EXIT
c++ -std=c++17 -O2 -Wall -Wextra -Werror -fno-rtti -fno-exceptions -I"$PROJECT_ROOT/tests/stubs" "$PROJECT_ROOT/tests/native_tests.cpp" -o "$TEST_BUILD/native_tests"
"$TEST_BUILD/native_tests"
