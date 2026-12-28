#!/bin/sh
# Run tests in a separate MATLAB process without displaying figure windows.
# Optional argument: one MATLAB expression (default: component regression suite).
set -eu
if [ "$#" -gt 1 ]; then
    echo 'Usage: sh tests/run_background.sh [MATLAB-expression]' >&2
    exit 2
fi
ce_test_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
ce_test_matlab=${MATLAB_BIN:-matlab}
ce_test_command=${1:-"run('tests/run_tests.m')"}
exec "$ce_test_matlab" -noFigureWindows -sd "$ce_test_root" -batch "$ce_test_command"
