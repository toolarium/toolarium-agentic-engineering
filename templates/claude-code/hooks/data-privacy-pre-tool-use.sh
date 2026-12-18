#!/usr/bin/env bash

#########################################################################
#
# data-privacy-pre-tool-use.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Claude Code PreToolUse hook (data privacy, see include/data-privacy-common.sh):
# - Read: masks protected words with their tokens in a copy in the temp
#   folder and lets Claude read the copy. The copy is approved only for files
#   inside the project; outside, the user is still asked. Credential files,
#   privacy files and binary files are never masked, so the normal rules
#   apply to them.
# - Edit, Write, Bash, PowerShell, Monitor, Grep: replaces tokens in the tool input by the
#   original text before the tool runs, so edits, commands and searches work
#   on the real files (no permission decision of its own).
# - without a word list the hook does nothing; CB_VERBOSE=true writes an
#   audit log without the protected words; switched off by hooks=off in
#   .toolarium-agentic-engineering together with an Overrides entry
# Reads the hook input JSON from stdin; requires no jq.


tmpDir="${TMPDIR:-/tmp}"
claudeDir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
hookName="pre-tool-use"
credentialPattern='(\.ssh|\.gnupg|\.aws|\.azure|\.kube|\.password-store)/|\.git-credentials|[._]netrc|\.npmrc|\.pypirc|/\.env(\.[^/]*)?$|id_(rsa|dsa|ecdsa|ed25519)|\.(pem|key|p12|pfx|jks|keystore)$|/secrets/'
credentialPattern="$credentialPattern"'|claude-privacy-|custom-data-protection-(words|key)\.txt$'
. "$(dirname "$0")/include/data-privacy-common.sh"


#########################################################################
# seedMap: records the tokens of the listed spellings, so tokens of an
# earlier session can be resolved
#########################################################################
seedMap() {
	protectedWords | while IFS= read -r word; do
		printf '%s\t%s\n' "$(tokenFor "$word")" "$word"
	done | addToMap
}


#########################################################################
# maskRead: redirects a Read to a masked copy, if the file has matches
#########################################################################
maskRead() {
	filePath=$(jsonValue file_path | sed 's/\\\\/\//g')
	[ -n "$filePath" ] && [ -f "$filePath" ] || return 0
	printf '%s' "$filePath" | grep -Eq "$credentialPattern" && return 0
	grep -Iq . "$filePath" 2>/dev/null || return 0

	maskedFile="$tmpDir/claude-masked-$sessionId-$(printf '%s' "$filePath" | cksum | cut -d' ' -f1)-${filePath##*/}"
	tokens=$(maskFile "$filePath" "$maskedFile")
	[ -n "$tokens" ] || return 0
	logVerbose "masked $filePath: $tokens"

	decision="ask"
	case "$filePath" in "$projectDir"/*) decision="allow" ;; esac
	updatedInput="\"file_path\": \"$(jsonEscape "$maskedFile")\""
	for number in offset limit; do
		value=$(printf '%s' "$hookInput" | grep -o "\"$number\"[[:space:]]*:[[:space:]]*[0-9][0-9]*" | head -n 1 | sed 's/.*:[[:space:]]*//')
		[ -n "$value" ] && updatedInput="$updatedInput, \"$number\": $value"
	done
	printf '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "%s", "permissionDecisionReason": "Protected words masked (data privacy)", "updatedInput": {%s}, "additionalContext": "Protected words in this file are replaced by tokens p_<hex> (data privacy). Keep the tokens exactly as they are in code, text and commands; never try to guess or reveal the original words."}}\n' "$decision" "$updatedInput"
}


#########################################################################
# unmaskInput: replaces tokens in the tool input by the original text
#########################################################################
unmaskInput() {
	toolInput=$(printf '%s' "$hookInput" | extractJsonValue tool_input)
	printf '%s' "$toolInput" | grep -Eq "$tokenPattern" || return 0
	[ -s "$mappingFile" ] || return 0

	inputFile=$(mktemp)
	printf '%s\n' "$toolInput" > "$inputFile"
	updatedInput=$(unmaskFile "$inputFile" json)
	rm -f "$inputFile"
	[ "$updatedInput" = "$toolInput" ] && return 0

	logVerbose "unmasked tokens in the input of $toolName"
	printf '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "updatedInput": %s}}\n' "$updatedInput"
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
case "$toolName" in Read|Edit|Write|Bash|PowerShell|Monitor|Grep) ;; *) exit 0 ;; esac

initPrivacy words || exit 0
seedMap

if [ "$toolName" = "Read" ]; then maskRead; else unmaskInput; fi
exit 0


#########################################################################
# EOF
#########################################################################
