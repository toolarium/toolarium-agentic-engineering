#!/usr/bin/env bash

#########################################################################
#
# organization-hooks.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Claude Code hook dispatcher for the organization layer, registered once
# per supported event (SessionStart, UserPromptSubmit, PreToolUse,
# PostToolUse, Stop). Resolves the cb organization config of the current
# project (include/organization-common.sh) and runs the hooks of its
# agentic/hooks.json that match the event, so every project gets the hooks
# of its own organization. The hooks of the general config the organization
# inherits (parent/agentic/hooks.json) run first.
# - each command runs with bash in the project folder, gets the hook input
#   on stdin and AGENTIC_ORGANIZATION_DIR (the agentic/ folder its hooks.json
#   belongs to) in the environment
# - exit code 2 of a hook blocks (its stderr is passed on) and stops the
#   remaining hooks; other non-zero exit codes are reported on stderr
# - output: the first JSON output (starting with {) is passed on, further
#   JSON output is dropped with a warning; plain text output is combined
#   and passed on if no hook printed JSON
# - switched off by hooks=off in .toolarium-agentic-engineering, only
#   together with a recorded Overrides entry
# Reads the hook input JSON from stdin; requires no jq.


hookDir=$(cd "$(dirname "$0")" 2>/dev/null && pwd)
agenticHome=$(cd "$hookDir/../../.." 2>/dev/null && pwd)
tmpDir="${TMPDIR:-/tmp}"
. "$hookDir/include/organization-common.sh"


#########################################################################
# jsonValue: prints a raw (still JSON-escaped) string value of the input
#########################################################################
jsonValue() {
	printf '%s' "$hookInput" | grep -o "\"$1\"[[:space:]]*:[[:space:]]*\"\\([^\"\\\\]\\|\\\\.\\)*\"" | head -n 1 \
		| sed -E "s/^\"$1\"[[:space:]]*:[[:space:]]*\"(.*)\"$/\\1/"
}


#########################################################################
# optedOut: true if the project set hooks=off in .toolarium-agentic-engineering
# and recorded it in the Overrides table of AGENTS.md or CLAUDE.md
#########################################################################
optedOut() {
	! [ -r "$projectDir/.toolarium-agentic-engineering" ] && return 1
	tr -d '\r' < "$projectDir/.toolarium-agentic-engineering" | grep -Eq '^[[:space:]]*hooks[[:space:]]*=[[:space:]]*off[[:space:]]*$' || return 1
	cat "$projectDir/AGENTS.md" "$projectDir/CLAUDE.md" 2>/dev/null | tr -d '\r' \
		| grep -Eq '^\|[[:space:]]*[0-9]{4}-[0-9]{2}-[0-9]{2}[[:space:]]*\|.*toolarium-agentic-engineering'
}


#########################################################################
# layerCommands: prints the matching commands of a layer's hooks.json ($1),
# one per line as <agentic dir><TAB><command>
#########################################################################
layerCommands() {
	[ -n "$1" ] && [ -r "$1/hooks.json" ] || return 0
	awk -v scriptName=organization-hooks -v hooksFile="$1/hooks.json" \
		-v eventName="$eventName" -v matchValue="$matchValue" \
		-f "$agenticHome/bin/include/json.awk" -f "$hookDir/include/organization-hooks.awk" \
		| while IFS= read -r command; do [ -n "$command" ] && printf '%s\t%s\n' "$1" "$command"; done
}


#########################################################################
# runHooks: runs the commands (one per line in $1 as <agentic dir><TAB>
# <command>), combines their output
#########################################################################
runHooks() {
	jsonOutput=""
	textOutput=""
	errorFile=$(mktemp)
	while IFS= read -r line; do
		[ -z "$line" ] && continue
		layerDir="${line%%	*}"
		command="${line#*	}"
		output=$(printf '%s' "$hookInput" | (cd "$projectDir" 2>/dev/null; AGENTIC_ORGANIZATION_DIR="$layerDir" && export AGENTIC_ORGANIZATION_DIR; bash -c "$command") 2> "$errorFile")
		rc=$?
		if [ $rc -eq 2 ]; then
			cat "$errorFile" >&2
			rm -f "$errorFile"
			exit 2
		fi
		[ $rc -ne 0 ] && { echo "organization-hooks: exit code $rc of: $command"; cat "$errorFile"; } >&2
		trimmed="${output#"${output%%[![:space:]]*}"}"
		[ -z "$trimmed" ] && continue
		case "$trimmed" in
			\{*)
				if [ -z "$jsonOutput" ]; then jsonOutput="$trimmed"
				else echo "organization-hooks: dropped the JSON output of a further $eventName hook: $command" >&2
				fi ;;
			*) textOutput="$textOutput$output
" ;;
		esac
	done <<EOF
$1
EOF
	rm -f "$errorFile"
	if [ -n "$jsonOutput" ]; then
		[ -n "$textOutput" ] && echo "organization-hooks: dropped plain text output of $eventName hooks (another hook printed JSON)" >&2
		printf '%s\n' "$jsonOutput"
	elif [ -n "$textOutput" ]; then
		printf '%s' "$textOutput"
	fi
}


#########################################################################
# main
#########################################################################
projectDir="${CLAUDE_PROJECT_DIR:-$PWD}"
projectDir="${projectDir//\\//}"
IFS= read -r -d '' hookInput
optedOut && exit 0

# fast path without any process: runs on every tool call
resolveOrganizationConfig
[ -n "$organizationConfig" ] || exit 0
[ -r "$organizationConfig/agentic/hooks.json" ] || [ -r "$organizationConfig/parent/agentic/hooks.json" ] || exit 0
orgDir=$(organizationAgenticDir "$organizationConfig")
parentDir=$(parentAgenticDir "$organizationConfig")

eventName=$(jsonValue hook_event_name)
[ -z "$eventName" ] && eventName="$1"
case "$eventName" in
	PreToolUse|PostToolUse) matchValue=$(jsonValue tool_name) ;;
	SessionStart) matchValue=$(jsonValue source) ;;
	*) matchValue="" ;;
esac

commands="$(layerCommands "$parentDir")
$(layerCommands "$orgDir")"
runHooks "$commands"
exit 0


#########################################################################
# EOF
#########################################################################
