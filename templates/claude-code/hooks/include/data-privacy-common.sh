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
# the original spelling restorable.
# - matching ignores case; a match needs a boundary on both sides: start or
#   end, a non-letter (digit, _, punctuation, JSON escape) or a camelCase
#   transition, so AcmeClient, acmeService and acme_lock are caught, but not
#   corporate for corp
# - tokens are restored wherever they occur (they are unique)
# - word lists: custom-data-protection-words.txt, one word per line; the
#   lists of the organization, of the general config it inherits (parent/)
#   and of the project are combined
# - key: custom-data-protection-key.txt next to a word list (organization,
#   then general config, then project), else a local key generated once in
#   the Claude folder
# - lookup: $TMPDIR/claude-privacy-<session>.map (token<TAB>text)
# Expects: hookInput, projectDir, tmpDir, claudeDir, hookName.


. "$(dirname "${BASH_SOURCE[0]}")/organization-common.sh"
wordListName="custom-data-protection-words.txt"
keyName="custom-data-protection-key.txt"
tokenPattern='p_[0-9a-f]{12}'
boundaryAwk='
	function isLetter(c) { return c ~ /^[A-Za-z]$/ }
	function isUpper(c) { return c ~ /^[A-Z]$/ }
	function leftBoundary(line, at,   b) {
		if (at == 1) return 1
		b = substr(line, at - 1, 1)
		if (!isLetter(b)) return 1
		if (at > 2 && substr(line, at - 2, 1) == "\\" && b ~ /^[nrtbfu]$/) return 1
		return isUpper(substr(line, at, 1)) && !isUpper(b)
	}
	function rightBoundary(line, at, len,   a, l) {
		a = substr(line, at + len, 1); l = substr(line, at + len - 1, 1)
		if (a == "" || !isLetter(a)) return 1
		if (isUpper(a) && !isUpper(l)) return 1
		return isUpper(a) && isUpper(l) && substr(line, at + len + 1, 1) ~ /^[a-z]$/
	}'


#########################################################################
# jsonValue: prints a raw (still JSON-escaped) string value of the input
#########################################################################
jsonValue() {
	printf '%s' "$hookInput" | grep -o "\"$1\"[[:space:]]*:[[:space:]]*\"\\([^\"\\\\]\\|\\\\.\\)*\"" | head -n 1 \
		| sed -E "s/^\"$1\"[[:space:]]*:[[:space:]]*\"(.*)\"$/\\1/"
}


#########################################################################
# extractJsonValue: prints the raw JSON value (object, array, string or
# literal) of the first top-level-or-nested key $1 in stdin
#########################################################################
extractJsonValue() {
	awk -v key="\"$1\"" '
		{ text = text $0 "\n" }
		END {
			start = index(text, key)
			if (!start) exit
			i = start + length(key)
			while (i <= length(text) && substr(text, i, 1) ~ /[ \t\r\n:]/) i++
			c = substr(text, i, 1)
			if (c == "\"") {
				for (j = i + 1; j <= length(text); j++) {
					c = substr(text, j, 1)
					if (c == "\\") { j++; continue }
					if (c == "\"") { printf "%s", substr(text, i, j - i + 1); exit }
				}
				exit
			}
			if (c != "{" && c != "[") {
				for (j = i; j <= length(text) && substr(text, j, 1) !~ /[,}\] \t\r\n]/; j++) ;
				printf "%s", substr(text, i, j - i); exit
			}
			depth = 0; inString = 0
			for (j = i; j <= length(text); j++) {
				c = substr(text, j, 1)
				if (inString) {
					if (c == "\\") { j++; continue }
					if (c == "\"") inString = 0
					continue
				}
				if (c == "\"") inString = 1
				else if (c == "{" || c == "[") depth++
				else if (c == "}" || c == "]") { depth--; if (depth == 0) { printf "%s", substr(text, i, j - i + 1); exit } }
			}
		}'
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
# findPrivacyFiles: prints the readable copies of a privacy file (word list
# or key), one path per line, in this order: conf/ of the project's cb
# organization config (see organization-common.sh), conf/ of the general
# config it inherits (parent/conf), the project's conf/
#########################################################################
findPrivacyFiles() {
	resolveOrganizationConfig
	if [ -n "$organizationConfig" ]; then
		[ -r "$organizationConfig/conf/$1" ] && printf '%s\n' "$organizationConfig/conf/$1"
		[ -r "$organizationConfig/parent/conf/$1" ] && printf '%s\n' "$organizationConfig/parent/conf/$1"
	fi
	[ -r "$projectDir/conf/$1" ] && printf '%s\n' "$projectDir/conf/$1"
}


#########################################################################
# privacyActive: true if there is a word list, or a token lookup of an
# earlier masking still to be restored; starts no process (fast path, the
# hooks run on every tool call)
#########################################################################
privacyActive() {
	resolveOrganizationConfig
	[ -r "$projectDir/conf/$wordListName" ] && return 0
	if [ -n "$organizationConfig" ]; then
		[ -r "$organizationConfig/conf/$wordListName" ] || [ -r "$organizationConfig/parent/conf/$wordListName" ] && return 0
	fi
	for lookupFile in "$tmpDir"/claude-privacy-*.map; do [ -s "$lookupFile" ] && return 0; done
	return 1
}


#########################################################################
# findWordLists: prints all word lists, one path per line (they are combined)
#########################################################################
findWordLists() {
	findPrivacyFiles "$wordListName"
}


#########################################################################
# privacyKey: prints the secret key (the first key of findPrivacyFiles,
# else the local key)
#########################################################################
privacyKey() {
	keyFile=$(findPrivacyFiles "$keyName" | head -n 1)
	if [ -z "$keyFile" ]; then
		keyFile="$claudeDir/toolarium-data-privacy.key"
		if ! [ -s "$keyFile" ]; then
			mkdir -p "$claudeDir" && od -An -N32 -tx1 /dev/urandom | tr -d ' \n' > "$keyFile"
		fi
	fi
	tr -d '\r\n' < "$keyFile"
}


#########################################################################
# initPrivacy: sets sessionId and mappingFile; with $1=words also wordList
# and privacyKey (returns 1 without a word list)
#########################################################################
initPrivacy() {
	sessionId=$(jsonValue session_id | tr -dc 'a-zA-Z0-9-')
	[ -z "$sessionId" ] && sessionId="default"
	mappingFile="$tmpDir/claude-privacy-$sessionId.map"
	[ "$1" = "words" ] || return 0
	wordLists=$(findWordLists)
	[ -n "$wordLists" ] || return 1
	privacyKey=$(privacyKey)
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
# protectedWords: prints the protected words of all lists, one per line
#########################################################################
protectedWords() {
	printf '%s\n' "$wordLists" | while IFS= read -r list; do
		[ -n "$list" ] && tr -d '\r' < "$list"
	done | grep -Ev '^[[:space:]]*(#|$)' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | awk '!seen[tolower($0)]++'
}


#########################################################################
# findMatches: prints every distinct text in file $1 that matches a
# protected word case-insensitively with boundaries on both sides
#########################################################################
findMatches() {
	PRIVACY_WORDS=$(protectedWords) awk "$boundaryAwk"'
		BEGIN { count = split(ENVIRON["PRIVACY_WORDS"], word, "\n"); for (i = 1; i <= count; i++) word[i] = tolower(word[i]) }
		{
			lower = tolower($0)
			for (i = 1; i <= count; i++) {
				if (word[i] == "") continue
				start = 1
				while ((pos = index(substr(lower, start), word[i])) > 0) {
					at = start + pos - 1
					if (leftBoundary($0, at) && rightBoundary($0, at, length(word[i]))) seen[substr($0, at, length(word[i]))] = 1
					start = at + 1
				}
			}
		}
		END { for (text in seen) print text }' "$1"
}


#########################################################################
# replaceExact: replaces occurrences in file $1 (to stdout) using the
# pairs in file $2 (search<TAB>replacement), case-sensitive; with
# $3=bounded only where findMatches would match, else everywhere
#########################################################################
replaceExact() {
	awk -v pairsFile="$2" -v bounded="$3" "$boundaryAwk"'
		BEGIN { while ((getline line < pairsFile) > 0) { split(line, part, "\t"); if (part[1] != "") { n++; from[n] = part[1]; to[n] = part[2] } } }
		{
			for (i = 1; i <= n; i++) {
				out = ""; rest = $0; done = 0
				while ((pos = index(rest, from[i])) > 0) {
					line = out rest; at = length(out) + pos
					if (bounded != "bounded" || (leftBoundary(line, at) && rightBoundary(line, at, length(from[i])))) {
						out = out substr(rest, 1, pos - 1) to[i]
					} else {
						out = out substr(rest, 1, pos - 1 + length(from[i]))
					}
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
# maskFile: writes file $1 with protected words replaced by tokens to $2,
# records the tokens and prints them (nothing if there was no match)
#########################################################################
maskFile() {
	pairsFile=$(mktemp)
	findMatches "$1" | awk '{ print length($0) "\t" $0 }' | sort -rn | cut -f2- | while IFS= read -r text; do
		printf '%s\t%s\n' "$text" "$(tokenFor "$text")"
	done > "$pairsFile"
	if [ -s "$pairsFile" ]; then
		awk -F'\t' '{ print $2 "\t" $1 }' "$pairsFile" | addToMap
		replaceExact "$1" "$pairsFile" bounded > "$2"
		cut -f2 "$pairsFile" | paste -sd' ' -
	fi
	rm -f "$pairsFile"
}


#########################################################################
# unmaskFile: writes file $1 with all known tokens restored to stdout;
# with $2=json the original text is JSON-escaped
#########################################################################
unmaskFile() {
	pairsFile=$(mktemp)
	while IFS="$(printf '\t')" read -r token text; do
		[ "$2" = "json" ] && text=$(jsonEscape "$text")
		printf '%s\t%s\n' "$token" "$text"
	done < "$mappingFile" > "$pairsFile"
	replaceExact "$1" "$pairsFile"
	rm -f "$pairsFile"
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
