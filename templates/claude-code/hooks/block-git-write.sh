#!/usr/bin/env bash

#########################################################################
#
# block-git-write.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Claude Code PreToolUse hook (Bash|PowerShell|Monitor): denies shell commands
# that commit, push or stash with git; only a human does that.
# Complements the deny rules in settings.json, which match the beginning of a
# command: the hook searches the whole command text, so it also finds git with
# global options (git -C dir ...), with a path or .exe, inside bash -c, awk,
# xargs or other programs, and definitions of git aliases for these commands.
# It is strict: a command that only mentions such a git command is denied too.
# Text matching is a safety net, not a security boundary: a script or build
# task that runs git is not recognized (scripts in the temp work folder are
# checked by check-temp-script.sh). Pushing is only ruled out if the agent has
# no push credentials. Other commands that create commits (merge, revert,
# cherry-pick, am) are not denied here; they need the user's permission.
# There is no project opt-out (hooks=off in .toolarium-agentic-engineering does
# not apply), like for the deny rules of the user settings.
# Implements docs/practices/enforce-rules-in-the-harness.md.
# Reads the hook input JSON from stdin; requires no jq.


LC_ALL=C
export LC_ALL

gitWord='(^|[^a-z0-9_.-])git(\.exe)?[])}]*'
# global options, with the value of those that take one
gitOptions='([[:space:]]+(-c|--(git-dir|work-tree|namespace|config-env|attr-source|super-prefix))[[:space:]]+[^[:space:];|&]+|[[:space:]]+(-p|--?[a-z][a-z-]+(=[^[:space:];|&]*)?))*'
writeWord='(commit|commit-tree|push|send-pack|http-push|stash)([^a-z0-9_-]|$)'
# git <subcommand>, also after global options (git -C dir <subcommand>)
gitWritePattern="$gitWord$gitOptions"'[[:space:]]+[@(]*((lfs|subtree)[[:space:]]+)?'"$writeWord"
# git-<subcommand> called directly
gitWritePattern="$gitWritePattern"'|(^|[^a-z0-9_.-])git-(commit|push|stash)([[:space:];|&]|$)'
# alias.<name>=<subcommand> or alias.<name> <subcommand>
gitWritePattern="$gitWritePattern"'|alias\.[^[:space:]=]+[[:space:]=]+([^;|&]*[^a-z0-9_-])?'"$writeWord"
# subcommand not visible in the text: git $command, git pu${x}sh, ... | xargs git
gitWritePattern="$gitWritePattern"'|'"$gitWord$gitOptions"'[[:space:]]+([a-z][a-z-]*[$`]|[$`@{])'
gitWritePattern="$gitWritePattern"'|xargs[[:space:]]([^;|&]*[^a-z0-9_.-])?git(\.exe)?'"$gitOptions"'[[:space:]]*([;|&]|$)'
# git behind another name: g=git; $g ..., alias g=git
gitWritePattern="$gitWritePattern"'|(^|[^a-z0-9_-])[a-z_][a-z0-9_]*[[:space:]]*=[[:space:]]*([^[:space:];|&]*/)?git(\.exe)?[[:space:]]*([;|&]|$)'


#########################################################################
# extractCommand: prints the value of tool_input.command, still escaped
#########################################################################
extractCommand() {
	printf '%s' "$1" | tr -d '\n' | grep -o '"command"[[:space:]]*:[[:space:]]*"\([^"\\]\|\\.\)*"' | head -n 1 \
		| sed 's/^"command"[[:space:]]*:[[:space:]]*"//; s/"$//'
}


#########################################################################
# shortenOptionValues: replaces quoted values of git options by _, so spaces
# and separators in them (git -C "R&D" ...) don't hide the subcommand
#########################################################################
shortenOptionValues() {
	sed -E -e ':a' \
		-e 's/(git(\.exe)?(\\")?[[:space:]]([^;|&"'"'"']*[[:space:]])?-[A-Za-z-]+[[:space:]=]+[^[:space:];|&"'"'"']*)(\\"[^"]*"|'"'"'[^'"'"']*'"'"')/\1_/' \
		-e 'ta'
}


#########################################################################
# normalizeCommand: resolves JSON escapes, joins continued lines, removes
# quotes; $1 replaces each remaining backslash (path separator or escape)
#########################################################################
normalizeCommand() {
	marker=$(printf '\001')
	sed -e "s/\\\\\\\\/$marker/g" \
		-e "s/$marker\\\\r\\\\n//g; s/$marker\\\\n//g; s/\`\\\\r\\\\n/ /g; s/\`\\\\n/ /g" \
		-e 's/\\[rn]/;/g; s/\\t/ /g; s/\\u0026/\&/g; s/\\u0027//g; s/\\"//g; s/\\//g' \
		-e "s/'//g; s/,/ /g; s/\\\${IFS}/ /g; s/\\\$IFS/ /g" \
		-e "s|$marker|$1|g"
}


#########################################################################
# isRelevant: true if the hook input can contain a git write command at all;
# only shell builtins, so other commands are not slowed down
#########################################################################
isRelevant() {
	text=${1//\\\\\\r\\n/}
	text=${text//\\\\\\n/}
	text=${text//[\\\"\']/}
	shopt -s nocasematch
	case "$text" in *git*) ;; *) return 1 ;; esac
	case "$text" in *commit*|*push*|*stash*|*send-pack*|*xargs*|*[=\$\`@{]*) return 0 ;; esac
	return 1
}


#########################################################################
# main
#########################################################################
hookInput=$(cat)
isRelevant "$hookInput" || exit 0
shellCommand=$(extractCommand "$hookInput")
[ -z "$shellCommand" ] && exit 0

# backslash read as path separator (C:\Git\git.exe) and as escape (g\it), and with quoted option values shortened
# (no pipe into grep -q: it stops at the first match, and sed then reports a broken pipe where SIGPIPE is ignored)
normalizedCommands=$(printf '%s\n' "$shellCommand" | normalizeCommand '/'
	printf '%s\n' "$shellCommand" | normalizeCommand ''
	printf '%s\n' "$shellCommand" | shortenOptionValues | normalizeCommand '/')
if grep -Eiq "$gitWritePattern" <<< "$normalizedCommands"; then
	printf '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": "Command commits, pushes or stashes with git, mentions such a command, or hides the git subcommand. Only the user does that: propose a commit message instead, and never work around this with scripts, aliases or other tools. To search for such text, use the Grep tool."}}\n'
fi
exit 0


#########################################################################
# EOF
#########################################################################
