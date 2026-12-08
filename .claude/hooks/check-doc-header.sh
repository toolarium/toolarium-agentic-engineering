#!/usr/bin/env bash

#########################################################################
#
# check-doc-header.sh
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


# Claude Code PostToolUse hook (Edit|Write): checks that edited documentation
# files carry the required header, see CLAUDE.md and docs/adr/README.md.
# - content files in docs/ (practices, principles, patterns, anti-patterns, harness):
#   Status / Applies to / Last verified
# - ADRs (docs/adr/NNNN-*.md): Status / Date
# On a missing or invalid header the reason is fed back to Claude as JSON.
# Reads the hook input JSON from stdin; requires no jq.


#########################################################################
# extractFilePath: reads tool_input.file_path from the hook input
#########################################################################
extractFilePath() {
	printf '%s' "$1" \
		| grep -o '"file_path"[[:space:]]*:[[:space:]]*"[^"]*"' | head -n 1 \
		| sed -E 's/^"file_path"[[:space:]]*:[[:space:]]*"(.*)"$/\1/; s/\\+/\//g'
}


#########################################################################
# documentKind: prints content, adr or nothing for the given file
#########################################################################
documentKind() {
	docFile="$1"
	case "$docFile" in *.md) ;; *) return ;; esac
	relativePath=${docFile#*/docs/}
	[ "$relativePath" = "$docFile" ] && return
	docSection=${relativePath%%/*}
	docName=${docFile##*/}

	case "$docSection" in
		adr)
			case "$docName" in [0-9][0-9][0-9][0-9]-*) echo "adr" ;; esac ;;
		practices|principles|patterns|anti-patterns|harness)
			[ "$docName" != "README.md" ] || [ "$docSection" = "harness" ] && echo "content" ;;
	esac
}


#########################################################################
# readHeader: prints the '- **Key:** value' lines as 'key=value'
#########################################################################
readHeader() {
	head -n 15 "$1" | tr -d '\r' \
		| sed -n 's/^- \*\*\([^:]*\):\*\*[[:space:]]*\(.*\)$/\1=\2/p' \
		| awk -F= '{ printf "%s=", tolower($1); sub(/^[^=]*=/, ""); print }'
}


#########################################################################
# header helpers
#########################################################################
hasField() { printf '%s\n' "$docHeader" | grep -q "^$1="; }
getField() { printf '%s\n' "$docHeader" | grep "^$1=" | head -n 1 | cut -d= -f2-; }
isDate() { printf '%s' "$1" | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}'; }
addProblem() { problems="${problems:+$problems; }$1"; }


#########################################################################
# checkContentHeader
#########################################################################
checkContentHeader() {
	docStatus=$(getField "status")
	if ! hasField "status"; then
		addProblem "missing '- **Status:**' line"
	else
		case "$docStatus" in
			draft|proposed|adopted|deprecated) ;;
			*) addProblem "Status must be one of: draft, proposed, adopted, deprecated" ;;
		esac
	fi

	[ -z "$(getField "applies to")" ] && addProblem "missing '- **Applies to:**' line"

	if ! hasField "last verified"; then
		addProblem "missing '- **Last verified:**' line"
	elif ! isDate "$(getField "last verified")"; then
		addProblem "Last verified must start with a date YYYY-MM-DD"
	fi
}


#########################################################################
# checkAdrHeader
#########################################################################
checkAdrHeader() {
	docStatus=$(getField "status")
	if ! hasField "status"; then
		addProblem "missing '- **Status:**' line"
	elif ! printf '%s' "$docStatus" | grep -Eq '^(proposed|accepted|deprecated|superseded by [0-9]{4})$'; then
		addProblem "Status must be proposed, accepted, deprecated or 'superseded by NNNN'"
	fi

	isDate "$(getField "date")" || addProblem "missing or invalid '- **Date:** YYYY-MM-DD' line"
}


#########################################################################
# main
#########################################################################
hookInput=$(cat)
docFile=$(extractFilePath "$hookInput")
[ -z "$docFile" ] && exit 0

docKind=$(documentKind "$docFile")
[ -z "$docKind" ] && exit 0
! [ -r "$docFile" ] && exit 0

docHeader=$(readHeader "$docFile")
problems=
[ "$docKind" = "content" ] && checkContentHeader
[ "$docKind" = "adr" ] && checkAdrHeader

if [ -n "$problems" ]; then
	reason="${docFile##*/}: header incomplete - $problems. See .claude/skills/new-practice/template.md and docs/adr/README.md."
	reason=$(printf '%s' "$reason" | sed 's/\\/\\\\/g; s/"/\\"/g')
	printf '{"decision": "block", "reason": "%s"}\n' "$reason"
fi
exit 0


#########################################################################
# EOF
#########################################################################
