#!/usr/bin/env bash

#########################################################################
#
# check-temp-script.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Claude Code PreToolUse hook (Bash): checks shell scripts (*.sh) in the temp
# work folder <temp>/toolarium-agentic-engineering before they are run, and
# denies them if they contain
# - a git commit, push or stash (checked with block-git-write.sh)
# - access to credentials (checked with block-credential-access.sh)
# - a call of gradlew or gradle (checked with block-gradle.sh)
# - a command of a managed deny rule
# It never approves a script: without an objection there is no output, and the
# normal permission prompt decides. A text check can't prove a script harmless.
# Text matching is a safety net, not a security boundary.
# Implements docs/practices/enforce-rules-in-the-harness.md.
# Reads the hook input JSON from stdin; requires no jq.


LC_ALL=C
export LC_ALL

# most commands run no script: leave before anything else is started
hookInput=$(cat)
case "$hookInput" in *.sh*) ;; *) exit 0 ;; esac

hookDir=$(cd "$(dirname "$0")" && pwd)
workFolder="toolarium-agentic-engineering"
managedFile="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/toolarium-agentic-engineering.managed"


#########################################################################
# extractCommand: prints the value of tool_input.command, unescaped; a
# backslash becomes / and a line break ;
#########################################################################
extractCommand() {
	printf '%s' "$1" | tr -d '\n' | grep -o '"command"[[:space:]]*:[[:space:]]*"\([^"\\]\|\\.\)*"' | head -n 1 \
		| sed 's/^"command"[[:space:]]*:[[:space:]]*"//; s/"$//; s/\\\\/\//g; s/\\[rn]/;/g; s/\\t/ /g; s/\\"/"/g'
}


#########################################################################
# expandPath: replaces a leading ~, $HOME, $TMPDIR, $TEMP or $TMP by its value
#########################################################################
expandPath() {
	case "$1" in
		"~/"*) printf '%s\n' "$HOME/${1#*/}" ;;
		'$HOME/'*|'${HOME}/'*) printf '%s\n' "$HOME/${1#*/}" ;;
		'$TMPDIR/'*|'${TMPDIR}/'*) printf '%s\n' "${TMPDIR:-/tmp}/${1#*/}" ;;
		'$TEMP/'*|'${TEMP}/'*|'$TMP/'*|'${TMP}/'*) printf '%s\n' "${TEMP:-/tmp}/${1#*/}" ;;
		*) printf '%s\n' "$1" ;;
	esac
}


#########################################################################
# physicalPath: prints the real absolute path of a folder, on Windows as C:/...
#########################################################################
physicalPath() {
	(cd -P "$1" 2>/dev/null && { pwd -W 2>/dev/null || pwd -P; })
}


#########################################################################
# isInWorkFolder: true if the folder is in <temp>/toolarium-agentic-engineering
#########################################################################
isInWorkFolder() {
	folder=$(physicalPath "$1")
	[ -z "$folder" ] && return 1
	for tempDir in /tmp "$TMPDIR" "$TEMP"; do
		[ -n "$tempDir" ] && [ -d "$tempDir/$workFolder" ] || continue
		workDir=$(physicalPath "$tempDir")/$workFolder
		case "$folder/" in "$workDir"/*) return 0 ;; esac
	done
	return 1
}


#########################################################################
# checkWith: runs the hook $1 on the text of the script $2; prints its
# decision, nothing if it has no objection
#########################################################################
checkWith() {
	{
		printf '{"tool_name":"Bash","tool_input":{"command":"'
		tr -d '\r\000' < "$2" | sed 's/\\/\\\\/g; s/"/\\"/g; s/	/\\t/g' | awk '{ printf "%s\\n", $0 }'
		printf '"}}'
	} | bash "$hookDir/$1"
}


#########################################################################
# containsDeniedCommand: true if the script contains the command of a managed
# rule deny Bash(...); * matches any text, a space any white space
#########################################################################
containsDeniedCommand() {
	! [ -r "$managedFile" ] && return 1
	rulePatterns=$(tr -d '\r' < "$managedFile" | sed -n 's/^deny[[:space:]]\{1,\}Bash(\(.*\))[[:space:]]*$/\1/p' \
		| sed -e 's/:\*$/ */' -e 's/[][\.^$+?(){}|]/\\&/g' -e 's/ \*$/([^A-Za-z0-9_-]|$)/' -e 's/^\(.*[^)]\)\*$/\1/' -e 's/\([^)]\)\*/\1.*/g' \
			-e 's/ /[[:space:]]+/g' -e 's/^/(^|[^A-Za-z0-9_.-])/')
	[ -z "$rulePatterns" ] && return 1
	tr -d '\r\000' < "$1" | grep -Eq -- "$rulePatterns"
}


#########################################################################
# deny: prints the hook decision with the reason $1
#########################################################################
deny() {
	printf '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": "%s"}}\n' "$1"
	exit 0
}


#########################################################################
# checkScript: denies the command if the script $1 is in the work folder and
# contains a forbidden action
#########################################################################
checkScript() {
	[ -f "$1" ] && isInWorkFolder "$(dirname "$1")" || return 0
	[ -n "$(checkWith block-git-write.sh "$1")" ] \
		&& deny "The script contains a git commit, push or stash, or hides the git subcommand. This is denied, also through scripts: propose a commit message, the user does it."
	[ -n "$(checkWith block-credential-access.sh "$1")" ] \
		&& deny "The script references credentials or the opt-out file. This is denied, also through scripts: ask the user."
	containsDeniedCommand "$1" \
		&& deny "The script contains a command that a deny rule forbids. This is denied, also through scripts: ask the user."
	[ -n "$(checkWith block-gradle.sh "$1")" ] \
		&& deny "The script runs gradlew or gradle. This is denied, also through scripts: use cb instead."
	return 0
}


#########################################################################
# main
#########################################################################
shellCommand=$(extractCommand "$hookInput")

# every script named in the command, as given and relative to every folder the command changes to
folders=$(printf '%s\n' "$shellCommand" | tr ';&|()' '\n' | sed -nE 's/^[[:space:]]*(cd|pushd)[[:space:]]+"?([^"]*[^"[:space:]])"?[[:space:]]*$/\2/p')
scripts=$(printf '%s\n' "$shellCommand" | tr ' "'"'"';|&<>()' '\n' | grep '\.sh$')
while IFS= read -r script; do
	[ -z "$script" ] && continue
	script=$(expandPath "$script")
	checkScript "$script"
	while IFS= read -r folder; do
		[ -n "$folder" ] && checkScript "$(expandPath "$folder")/$script"
	done <<EOF
$folders
EOF
done <<EOF
$scripts
EOF
exit 0


#########################################################################
# EOF
#########################################################################
