#!/usr/bin/env bash

#########################################################################
#
# stop-require-tests.sh
#
# Copyright by toolarium, all rights reserved.
#
# This file is part of the toolarium agentic-engineering.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
#########################################################################


# Claude Code Stop hook template: runs the test suite before Claude may finish
# and feeds failures back so Claude fixes them.
# Implements docs/practices/plan-implement-verify.md and fast-precise-feedback.md.
# - TEST_COMMAND: the test command (default: cb test -q if the toolarium
#   common-build wrapper cb is available, otherwise ./gradlew test -q)
# - skipped when the working tree has no changes (e.g. a pure question turn)
# - blocks once; if tests still fail on the forced continuation
#   (stop_hook_active=true), Claude may stop and the user is warned instead,
#   so the hook never loops on a failure Claude cannot fix
# Reads the hook input JSON from stdin; requires no jq.


outputLines=30


#########################################################################
# defaultTestCommand: prefers the common-build wrapper cb over gradlew
#########################################################################
defaultTestCommand() {
	command -v cb >/dev/null 2>&1 && echo "cb test -q" && return
	echo "./gradlew test -q"
}


#########################################################################
# jsonEscape: escapes stdin for use inside a JSON string
#########################################################################
jsonEscape() {
	tr -d '\r' | sed 's/\\/\\\\/g; s/"/\\"/g; s/	/\\t/g' | awk '{ printf "%s\\n", $0 }'
}


#########################################################################
# main
#########################################################################
testCommand="$TEST_COMMAND"
[ -z "$testCommand" ] && testCommand=$(defaultTestCommand)

hookInput=$(cat)
stopHookActive=false
printf '%s' "$hookInput" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && stopHookActive=true

# nothing changed: nothing to verify
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && [ -z "$(git status --porcelain 2>/dev/null)" ] && exit 0

testOutput=$(eval "$testCommand" 2>&1)
testResult=$?
[ $testResult -eq 0 ] && exit 0

escapedCommand=$(printf '%s' "$testCommand" | sed 's/\\/\\\\/g; s/"/\\"/g')
failureTail=$(printf '%s\n' "$testOutput" | tail -n $outputLines | jsonEscape)
if [ "$stopHookActive" = "true" ]; then
	printf '{"systemMessage": "Tests still failing (%s, exit %s) - Claude stopped without fixing them."}\n' "$escapedCommand" "$testResult"
else
	printf '{"decision": "block", "reason": "Tests fail (%s, exit %s). Fix them before finishing. Last %s lines:\\n%s"}\n' \
		"$escapedCommand" "$testResult" "$outputLines" "$failureTail"
fi
exit 0


#########################################################################
# EOF
#########################################################################
