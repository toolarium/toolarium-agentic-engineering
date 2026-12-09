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
#   inside the project; outside, the user is still asked. Credential files
#   and binary files are never masked, so the normal rules apply to them.
# - Edit, Write, Bash, Grep: replaces tokens in the tool input by the
#   original text before the tool runs, so edits, commands and searches work
#   on the real files (no permission decision of its own).
# - without a word list the hook does nothing; CB_VERBOSE=true writes an
#   audit log without the protected words; switched off by hooks=off in
#   .toolarium-agentic-engineering together with an Overrides entry
# Reads the hook input JSON from stdin; requires no jq.


tmpDir="${TMPDIR:-/tmp}"
claudeDir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
hookName="pre-tool-use"
credentialPattern='(\.ssh|\.gnupg|\.aws|\.azure|\.kube|\.password-store)/|\.git-credentials|[._]netrc|\.npmrc|\.pypirc|/\.env(\.[^/]*)?$|id_(rsa|dsa|ecdsa|ed25519)|\.(pem|key|p12|pfx|jks|keystore)$|/secrets/|claude-privacy-'
. "$(dirname "$0")/include/data-privacy-common.sh"


#########################################################################
# extractToolInput: prints the raw JSON object of tool_input from stdin
#########################################################################
extractToolInput() {
	awk '
		{ text = text $0 "\n" }
		END {
			start = index(text, "\"tool_input\"")
			if (!start) exit
			i = start + length("\"tool_input\"")
			while (substr(text, i, 1) != "{" && i <= length(text)) i++
			depth = 0; inString = 0
			for (j = i; j <= length(text); j++) {
				c = substr(text, j, 1)
				if (inString) {
					if (c == "\\") { j++; continue }
					if (c == "\"") inString = 0
					continue
				}
				if (c == "\"") inString = 1
				else if (c == "{") depth++
				else if (c == "}") { depth--; if (depth == 0) { printf "%s", substr(text, i, j - i + 1); exit } }
			}
		}'
}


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

	pairsFile=$(mktemp)
	findMatches "$filePath" | while IFS= read -r text; do
		printf '%s\t%s\n' "$text" "$(tokenFor "$text")"
	done > "$pairsFile"
	if ! [ -s "$pairsFile" ]; then rm -f "$pairsFile"; return 0; fi
	awk -F'\t' '{ print $2 "\t" $1 }' "$pairsFile" | addToMap

	maskedFile="$tmpDir/claude-masked-$sessionId-$(printf '%s' "$filePath" | cksum | cut -d' ' -f1)-${filePath##*/}"
	replaceExact "$filePath" "$pairsFile" > "$maskedFile"
	logVerbose "masked $(wc -l < "$pairsFile" | tr -d ' ') distinct text(s) in $filePath: $(cut -f2 "$pairsFile" | paste -sd' ' -)"
	rm -f "$pairsFile"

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
	toolInput=$(printf '%s' "$hookInput" | extractToolInput)
	printf '%s' "$toolInput" | grep -Eq "$tokenPattern" || return 0
	[ -s "$mappingFile" ] || return 0

	pairsFile=$(mktemp)
	while IFS="$(printf '\t')" read -r token text; do
		printf '%s\t%s\n' "$token" "$(jsonEscape "$text")"
	done < "$mappingFile" > "$pairsFile"
	inputFile=$(mktemp)
	printf '%s\n' "$toolInput" > "$inputFile"
	updatedInput=$(replaceExact "$inputFile" "$pairsFile")
	rm -f "$pairsFile" "$inputFile"
	[ "$updatedInput" = "$toolInput" ] && return 0

	logVerbose "unmasked tokens in the input of $toolName"
	printf '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "updatedInput": %s}}\n' "$updatedInput"
}


#########################################################################
# main
#########################################################################
hookInput=$(cat)
projectDir=$(printf '%s' "${CLAUDE_PROJECT_DIR:-$PWD}" | sed 's/\\/\//g')
optedOut && exit 0
toolName=$(jsonValue tool_name)
case "$toolName" in Read|Edit|Write|Bash|Grep) ;; *) exit 0 ;; esac

wordList=$(findPrivacyFile "$wordListName")
[ -n "$wordList" ] || exit 0
sessionId=$(jsonValue session_id | tr -dc 'a-zA-Z0-9-')
[ -z "$sessionId" ] && sessionId="default"
mappingFile="$tmpDir/claude-privacy-$sessionId.map"
privacyKey=$(privacyKey)
seedMap

if [ "$toolName" = "Read" ]; then maskRead; else unmaskInput; fi
exit 0


#########################################################################
# EOF
#########################################################################
