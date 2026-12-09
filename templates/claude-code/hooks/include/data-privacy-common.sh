#!/usr/bin/env bash

#########################################################################
#
# data-privacy-common.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Shared functions of the data-privacy hooks (sourced, not executed).
# Protected words are replaced by tokens p_<12 hex>: the first 12 hex digits
# of SHA-256 over a secret key and the exact matched text. Tokens are
# deterministic (same word and key, same token), valid identifiers, and keep
# the original spelling restorable. Matching is case-insensitive and on
# whole words only.
# - word list: custom-data-protection-words.txt, one word per line
# - key: custom-data-protection-key.txt next to the word list (shared by the
#   organization), else a local key generated once in the Claude folder
# - lookup: $TMPDIR/claude-privacy-<session>.map (token<TAB>text)
# Expects: hookInput, projectDir, tmpDir, claudeDir.


wordListName="custom-data-protection-words.txt"
keyName="custom-data-protection-key.txt"
tokenPattern='p_[0-9a-f]{12}'


#########################################################################
# jsonValue: prints a raw (still JSON-escaped) string value of the input
#########################################################################
jsonValue() {
	printf '%s' "$hookInput" | grep -o "\"$1\"[[:space:]]*:[[:space:]]*\"\\([^\"\\\\]\\|\\\\.\\)*\"" | head -n 1 \
		| sed -E "s/^\"$1\"[[:space:]]*:[[:space:]]*\"(.*)\"$/\\1/"
}


#########################################################################
# jsonEscape: escapes a string for use inside a JSON string
#########################################################################
jsonEscape() {
	printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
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
# findPrivacyFile: prints the path of a privacy file (word list or key):
# cb organization config conf/, organization layer ../conf/, project
#########################################################################
findPrivacyFile() {
	if [ -n "$CB_CUSTOM_RUNTIME_CONFIG_PATH" ] && [ -r "$CB_CUSTOM_RUNTIME_CONFIG_PATH/conf/$1" ]; then
		printf '%s' "$CB_CUSTOM_RUNTIME_CONFIG_PATH/conf/$1"; return
	fi
	if [ -r "$claudeDir/toolarium-agentic-engineering.properties" ]; then
		organizationDir=$(tr -d '\r' < "$claudeDir/toolarium-agentic-engineering.properties" | grep '^organization=' | cut -d= -f2-)
		if [ -n "$organizationDir" ] && [ -r "$organizationDir/../conf/$1" ]; then
			printf '%s' "$organizationDir/../conf/$1"; return
		fi
	fi
	[ -r "$projectDir/guidelines/security/$1" ] && printf '%s' "$projectDir/guidelines/security/$1"
}


#########################################################################
# privacyKey: prints the secret key (organization key or local key)
#########################################################################
privacyKey() {
	keyFile=$(findPrivacyFile "$keyName")
	if [ -z "$keyFile" ]; then
		keyFile="$claudeDir/toolarium-data-privacy.key"
		if ! [ -s "$keyFile" ]; then
			mkdir -p "$claudeDir" && od -An -N32 -tx1 /dev/urandom | tr -d ' \n' > "$keyFile"
		fi
	fi
	tr -d '\r\n' < "$keyFile"
}


#########################################################################
# sha256Hex: prints the SHA-256 hex digest of stdin
#########################################################################
sha256Hex() {
	if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi
}


#########################################################################
# tokenFor: prints the token of an exact text
#########################################################################
tokenFor() {
	printf '%s\n%s' "$privacyKey" "$1" | sha256Hex | cut -c1-12 | sed 's/^/p_/'
}


#########################################################################
# protectedWords: prints the protected words, one per line
#########################################################################
protectedWords() {
	tr -d '\r' < "$wordList" | grep -Ev '^[[:space:]]*(#|$)' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'
}


#########################################################################
# findMatches: prints every distinct text in file $1 that matches a
# protected word case-insensitively as a whole word
#########################################################################
findMatches() {
	PRIVACY_WORDS=$(protectedWords) awk '
		BEGIN { count = split(ENVIRON["PRIVACY_WORDS"], word, "\n"); for (i = 1; i <= count; i++) word[i] = tolower(word[i]) }
		function isWordChar(c) { return c ~ /[A-Za-z0-9_]/ }
		{
			lower = tolower($0)
			for (i = 1; i <= count; i++) {
				if (word[i] == "") continue
				start = 1
				while ((pos = index(substr(lower, start), word[i])) > 0) {
					at = start + pos - 1
					before = (at > 1) ? substr($0, at - 1, 1) : ""
					after = substr($0, at + length(word[i]), 1)
					if (!isWordChar(before) && !isWordChar(after)) seen[substr($0, at, length(word[i]))] = 1
					start = at + length(word[i])
				}
			}
		}
		END { for (text in seen) print text }' "$1"
}


#########################################################################
# replaceExact: replaces whole-word occurrences in file $1 (to stdout)
# using the pairs in file $2 (search<TAB>replacement), case-sensitive
#########################################################################
replaceExact() {
	awk -v pairsFile="$2" '
		BEGIN { while ((getline line < pairsFile) > 0) { split(line, part, "\t"); if (part[1] != "") { n++; from[n] = part[1]; to[n] = part[2] } } }
		function isWordChar(c) { return c ~ /[A-Za-z0-9_]/ }
		{
			for (i = 1; i <= n; i++) {
				out = ""; rest = $0; previous = ""
				while ((pos = index(rest, from[i])) > 0) {
					before = (pos > 1) ? substr(rest, pos - 1, 1) : previous
					after = substr(rest, pos + length(from[i]), 1)
					if (!isWordChar(before) && !isWordChar(after)) {
						out = out substr(rest, 1, pos - 1) to[i]
					} else {
						out = out substr(rest, 1, pos - 1 + length(from[i]))
					}
					previous = substr(rest, pos + length(from[i]) - 1, 1)
					rest = substr(rest, pos + length(from[i]))
				}
				$0 = out rest
			}
			print
		}' "$1"
}


#########################################################################
# addToMap: records token<TAB>text pairs (from stdin) in the session map
#########################################################################
addToMap() {
	touch "$mappingFile"
	while IFS="$(printf '\t')" read -r token text; do
		grep -q "^$token	" "$mappingFile" || printf '%s\t%s\n' "$token" "$text" >> "$mappingFile"
	done
}


#########################################################################
# logVerbose: appends to the session audit log when CB_VERBOSE=true
# (never logs protected words, only tokens and file names)
#########################################################################
logVerbose() {
	[ "$CB_VERBOSE" = "true" ] || return 0
	echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$hookName] $*" >> "$tmpDir/claude-privacy-$sessionId.log"
}


#########################################################################
# EOF
#########################################################################
