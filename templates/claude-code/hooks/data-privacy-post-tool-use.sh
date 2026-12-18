#!/usr/bin/env bash

#########################################################################
#
# data-privacy-post-tool-use.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Claude Code PostToolUse hook (data privacy, see include/data-privacy-common.sh):
# - Write, Edit: safety net after the pre-hook — replaces any remaining
#   token in the written file by its original text and removes the
#   session's masked temp copies
# - any other tool (Bash, PowerShell, Monitor, Grep, Glob, WebFetch,
#   WebSearch, MCP tools):
#   replaces protected words in the tool output by their tokens before
#   Claude sees it (updatedToolOutput, same structure as the original)
# Reads the hook input JSON from stdin; requires no jq.


tmpDir="${TMPDIR:-/tmp}"
claudeDir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
hookName="post-tool-use"
. "$(dirname "$0")/include/data-privacy-common.sh"


#########################################################################
# restoreWrittenFile: restores remaining tokens in the written file
#########################################################################
restoreWrittenFile() {
	initPrivacy
	[ -s "$mappingFile" ] || return 0
	filePath=$(jsonValue file_path | sed 's/\\\\/\//g')
	[ -n "$filePath" ] && [ -f "$filePath" ] || return 0

	if grep -Eq "$tokenPattern" "$filePath"; then
		unmaskFile "$filePath" > "$filePath.privacy.tmp"
		if cmp -s "$filePath" "$filePath.privacy.tmp"; then
			rm -f "$filePath.privacy.tmp"
		else
			mv "$filePath.privacy.tmp" "$filePath"
			logVerbose "unmasked remaining tokens in $filePath"
		fi
	fi
	rm -f "$tmpDir"/claude-masked-"$sessionId"-*
}


#########################################################################
# maskOutput: replaces protected words in the tool output by tokens
#########################################################################
maskOutput() {
	initPrivacy words || return 0
	responseFile=$(mktemp)
	maskedFile=$(mktemp)
	printf '%s' "$hookInput" | extractJsonValue tool_response > "$responseFile"
	if [ -s "$responseFile" ]; then
		tokens=$(maskFile "$responseFile" "$maskedFile")
		if [ -n "$tokens" ]; then
			logVerbose "masked output of $toolName: $tokens"
			printf '{"hookSpecificOutput": {"hookEventName": "PostToolUse", "updatedToolOutput": %s}}\n' "$(cat "$maskedFile")"
		fi
	fi
	rm -f "$responseFile" "$maskedFile"
}


#########################################################################
# main
#########################################################################
IFS= read -r -d '' hookInput
projectDir="${CLAUDE_PROJECT_DIR:-$PWD}"
projectDir="${projectDir//\\//}"
optedOut && exit 0
privacyActive || exit 0
toolName=$(jsonValue tool_name)
case "$toolName" in
	Write|Edit) restoreWrittenFile ;;
	Read) ;;
	*) maskOutput ;;
esac
exit 0


#########################################################################
# EOF
#########################################################################
