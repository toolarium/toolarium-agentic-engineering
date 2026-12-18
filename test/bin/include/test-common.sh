#!/usr/bin/env bash

#########################################################################
#
# test-common.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Shared helpers for the test scripts in test/bin (sourced, not executed).
# Sets SRC_ROOT, TMPDIR (removed on exit), PASS and FAIL.


SRC_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
TMPDIR=$(mktemp -d 2>/dev/null || echo "/tmp/agentic-test-$$")
export TMPDIR
mkdir -p "$TMPDIR"
trap 'rm -rf "$TMPDIR"' EXIT
PASS=0
FAIL=0


#########################################################################
# assert: evaluates a condition string, counts and prints the result
#########################################################################
assert() {
	if eval "$2"; then
		PASS=$((PASS+1))
		echo "  PASS: $1"
	else
		FAIL=$((FAIL+1))
		echo "  FAIL: $1"
	fi
}


#########################################################################
# jsonEscape: escapes a string for use inside a JSON string
#########################################################################
jsonEscape() {
	printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}


#########################################################################
# isValidJson: true if the file parses as JSON (uses settings-merge.awk)
#########################################################################
isValidJson() {
	printf '{}' > "$TMPDIR/.empty-hooks.json"
	awk -v settingsFile="$1" -v managedFile=/dev/null -v hooksFile="$TMPDIR/.empty-hooks.json" -v hookMarkers=none \
		-f "$SRC_ROOT/bin/include/json.awk" -f "$SRC_ROOT/bin/include/settings-merge.awk" > /dev/null 2>&1
}


#########################################################################
# printResults: prints the summary and returns non-zero on failures
#########################################################################
printResults() {
	echo ""
	echo "Results: $PASS passed, $FAIL failed"
	[ $FAIL -eq 0 ]
}


#########################################################################
# EOF
#########################################################################
