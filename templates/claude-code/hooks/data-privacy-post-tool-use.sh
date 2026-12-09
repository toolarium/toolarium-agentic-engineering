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


# Claude Code PostToolUse hook (Write|Edit, data privacy, see
# include/data-privacy-common.sh): safety net after the pre-hook — replaces
# any remaining token in the written file by its original text and removes
# the session's masked temp copies.
# Reads the hook input JSON from stdin; requires no jq.


tmpDir="${TMPDIR:-/tmp}"
claudeDir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
hookName="post-tool-use"
. "$(dirname "$0")/include/data-privacy-common.sh"


#########################################################################
# main
#########################################################################
hookInput=$(cat)
projectDir=$(printf '%s' "${CLAUDE_PROJECT_DIR:-$PWD}" | sed 's/\\/\//g')
optedOut && exit 0
toolName=$(jsonValue tool_name)
case "$toolName" in Write|Edit) ;; *) exit 0 ;; esac

sessionId=$(jsonValue session_id | tr -dc 'a-zA-Z0-9-')
[ -z "$sessionId" ] && sessionId="default"
mappingFile="$tmpDir/claude-privacy-$sessionId.map"
[ -s "$mappingFile" ] || exit 0
filePath=$(jsonValue file_path | sed 's/\\\\/\//g')
[ -n "$filePath" ] && [ -f "$filePath" ] || exit 0

if grep -Eq "$tokenPattern" "$filePath"; then
	replaceExact "$filePath" "$mappingFile" > "$filePath.privacy.tmp"
	if cmp -s "$filePath" "$filePath.privacy.tmp"; then
		rm -f "$filePath.privacy.tmp"
	else
		mv "$filePath.privacy.tmp" "$filePath"
		logVerbose "unmasked remaining tokens in $filePath"
	fi
fi
rm -f "$tmpDir"/claude-masked-"$sessionId"-*
exit 0


#########################################################################
# EOF
#########################################################################
