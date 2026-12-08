#!/usr/bin/env bash

#########################################################################
#
# lint-edited-file.sh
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


# Claude Code PostToolUse hook template (Edit|Write): lints only the edited
# file and feeds findings back to Claude.
# Implements docs/practices/fast-precise-feedback.md.
# - LINT_COMMAND: linter called with the file as last argument (default: npx eslint)
# - LINT_EXTENSIONS: space separated file extensions to lint (default: js ts)
# Reads the hook input JSON from stdin; requires no jq.


lintCommand="${LINT_COMMAND:-npx eslint}"
lintExtensions="${LINT_EXTENSIONS:-js ts}"
outputLines=30


#########################################################################
# extractFilePath: reads tool_input.file_path from the hook input
#########################################################################
extractFilePath() {
	printf '%s' "$1" \
		| grep -o '"file_path"[[:space:]]*:[[:space:]]*"[^"]*"' | head -n 1 \
		| sed -E 's/^"file_path"[[:space:]]*:[[:space:]]*"(.*)"$/\1/; s/\\+/\//g'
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
editedFile=$(extractFilePath "$(cat)")
[ -z "$editedFile" ] && exit 0
! [ -r "$editedFile" ] && exit 0

fileExtension=${editedFile##*.}
case " $lintExtensions " in *" $fileExtension "*) ;; *) exit 0 ;; esac

lintOutput=$(eval "$lintCommand" '"$editedFile"' 2>&1)
lintResult=$?
[ $lintResult -eq 0 ] && exit 0

findings=$(printf '%s\n' "$lintOutput" | tail -n $outputLines | jsonEscape)
printf '{"decision": "block", "reason": "Lint findings in %s (exit %s):\\n%s"}\n' "${editedFile##*/}" "$lintResult" "$findings"
exit 0


#########################################################################
# EOF
#########################################################################
