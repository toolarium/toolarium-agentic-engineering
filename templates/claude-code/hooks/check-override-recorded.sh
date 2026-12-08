#!/usr/bin/env bash

#########################################################################
#
# check-override-recorded.sh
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


# Claude Code PostToolUse hook (Edit|Write): when .claude/settings.json is
# changed so that a rule gets relaxed compared to the last commit, requires a
# new row in the "Overrides" table of the project's AGENTS.md or CLAUDE.md.
# Relaxations: a deny or ask rule removed; an allow rule or additional
# directory added; disableBypassPermissionsMode / disableAutoMode removed;
# the sandbox switched off. Tightening a rule needs no entry.
# Expects one rule per line in settings.json; requires git, no jq.
# A project can switch the hook off with hooks=off in .toolarium-agentic-engineering,
# but only if the opt-out is recorded in the Overrides table.
# Implements docs/practices/enforce-rules-in-the-harness.md (record overrides).


#########################################################################
# extractFilePath: reads tool_input.file_path from the hook input
#########################################################################
extractFilePath() {
	printf '%s' "$1" \
		| grep -o '"file_path"[[:space:]]*:[[:space:]]*"[^"]*"' | head -n 1 \
		| sed -E 's/^"file_path"[[:space:]]*:[[:space:]]*"(.*)"$/\1/; s/\\+/\//g'
}


#########################################################################
# optedOut: true if the project set hooks=off in .toolarium-agentic-engineering
# and recorded it in the Overrides table of AGENTS.md or CLAUDE.md
#########################################################################
optedOut() {
	projectDir=$(printf '%s' "${CLAUDE_PROJECT_DIR:-$PWD}" | sed 's/\\/\//g')
	! [ -r "$projectDir/.toolarium-agentic-engineering" ] && return 1
	tr -d '\r' < "$projectDir/.toolarium-agentic-engineering" | grep -Eq '^[[:space:]]*hooks[[:space:]]*=[[:space:]]*off[[:space:]]*$' || return 1
	cat "$projectDir/AGENTS.md" "$projectDir/CLAUDE.md" 2>/dev/null | tr -d '\r' \
		| grep -Eq '^\|[[:space:]]*[0-9]{4}-[0-9]{2}-[0-9]{2}[[:space:]]*\|.*toolarium-agentic-engineering'
}


#########################################################################
# listRules: prints 'section<TAB>entry' for allow, ask, deny and
# additionalDirectories entries of a settings file read from stdin
#########################################################################
listRules() {
	tr -d '\r' | awk '
		/"(allow|ask|deny|additionalDirectories)"[[:space:]]*:[[:space:]]*\[/ {
			match($0, /"(allow|ask|deny|additionalDirectories)"/); section = substr($0, RSTART + 1, RLENGTH - 2)
		}
		section != "" && /^[[:space:]]*"[^"]*"[[:space:]]*,?[[:space:]]*$/ {
			entry = $0; gsub(/^[[:space:]]*"|"[[:space:]]*,?[[:space:]]*$/, "", entry); print section "\t" entry
		}
		section != "" && /\]/ { section = "" }'
}


#########################################################################
# hasFlag: true if the settings text contains the given key/value line
#########################################################################
hasFlag() {
	printf '%s\n' "$1" | tr -d '\r' | grep -Eq "\"$2\"[[:space:]]*:[[:space:]]*$3"
}


#########################################################################
# findRelaxations: prints one line per relaxed rule (old vs new settings)
#########################################################################
findRelaxations() {
	oldSettings="$1"
	newSettings="$2"
	oldRules=$(printf '%s\n' "$oldSettings" | listRules)
	newRules=$(printf '%s\n' "$newSettings" | listRules)

	printf '%s\n' "$oldRules" | grep -E '^(deny|ask)	' | while IFS= read -r rule; do
		printf '%s\n' "$newRules" | grep -Fxq "$rule" || echo "removed ${rule%%	*} rule ${rule#*	}"
	done
	printf '%s\n' "$newRules" | grep -E '^(allow|additionalDirectories)	' | while IFS= read -r rule; do
		printf '%s\n' "$oldRules" | grep -Fxq "$rule" || echo "added ${rule%%	*} entry ${rule#*	}"
	done
	for modeKey in disableBypassPermissionsMode disableAutoMode; do
		hasFlag "$oldSettings" "$modeKey" '"disable"' && ! hasFlag "$newSettings" "$modeKey" '"disable"' && echo "removed $modeKey"
	done
	hasFlag "$oldSettings" "enabled" 'true' && ! hasFlag "$newSettings" "enabled" 'true' && echo "sandbox no longer enabled"
}


#########################################################################
# overrideRecorded: true if AGENTS.md or CLAUDE.md got a new dated row
# since HEAD (tracked or new file)
#########################################################################
overrideRecorded() {
	for instructionFile in AGENTS.md CLAUDE.md; do
		! [ -r "$1/$instructionFile" ] && continue
		if git -C "$1" cat-file -e "HEAD:$instructionFile" 2>/dev/null; then
			git -C "$1" diff HEAD -- "$instructionFile" 2>/dev/null
		else
			sed 's/^/+/' "$1/$instructionFile"
		fi | tr -d '\r' | grep -Eq '^\+\|[[:space:]]*[0-9]{4}-[0-9]{2}-[0-9]{2}[[:space:]]*\|' && return 0
	done
	return 1
}


#########################################################################
# main
#########################################################################
optedOut && exit 0
settingsFile=$(extractFilePath "$(cat)")
case "$settingsFile" in */.claude/settings.json) ;; *) exit 0 ;; esac
! [ -r "$settingsFile" ] && exit 0

projectDir=${settingsFile%/.claude/settings.json}
oldSettings=$(git -C "$projectDir" show HEAD:.claude/settings.json 2>/dev/null) || exit 0
newSettings=$(cat "$settingsFile")

relaxations=$(findRelaxations "$oldSettings" "$newSettings")
[ -z "$relaxations" ] && exit 0
overrideRecorded "$projectDir" && exit 0

relaxationList=$(printf '%s\n' "$relaxations" | head -n 10 | sed 's/\\/\\\\/g; s/"/\\"/g' | awk '{ printf "- %s\\n", $0 }')
printf '{"decision": "block", "reason": "settings.json relaxes rules compared to the last commit, but neither AGENTS.md nor CLAUDE.md has a new Overrides entry. Only apply this if the user asked for it, then add a row to the Overrides table (| YYYY-MM-DD | rule | override | reason | by |). Relaxed:\\n%s"}\n' "$relaxationList"
exit 0


#########################################################################
# EOF
#########################################################################
