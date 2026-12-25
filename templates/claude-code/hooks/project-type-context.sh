#!/usr/bin/env bash

#########################################################################
#
# project-type-context.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Claude Code SessionStart hook: adds the project's guidelines to the
# session context (no project file is changed; skills load only when needed):
# - project type: reads projectType from gradle.properties and lists the
#   relevant guideline skills; quarkus with quarkus-jdbc or
#   quarkus-liquibase in build.gradle is treated as quarkus-database, the
#   deprecated type docker as container
# - lists: <home>/project-types/<type>.txt, plus the general and the
#   organization layer <layer>/project-types/<type>.txt; "include <type>"
#   reuses a list
# - organization layer: the agentic/ folder of the project's cb organization
#   config (include/organization-common.sh) and of the general config it
#   inherits (parent/agentic); adds their rules.md and definition-of-done.md
#   (general first) and lists
#   their skills: each layer's skills folder once, then name and description
#   per skill (they are read, not installed); an organization skill
#   replaces a general skill of the same name
# - output budget: Claude Code keeps only a preview of an additionalContext
#   over 10,000 characters (contextLimit); above contextBudget the
#   descriptions are shortened, then left out, so every skill name stays
#   visible; if the context still exceeds the limit (large rules), a
#   warning at its start and a systemMessage say so
# - switched off by hooks=off in .toolarium-agentic-engineering, only
#   together with a recorded Overrides entry
# Reads the hook input JSON from stdin; requires no jq.


hookDir=$(cd "$(dirname "$0")" 2>/dev/null && pwd)
agenticHome=$(cd "$hookDir/../../.." 2>/dev/null && pwd)
tmpDir="${TMPDIR:-/tmp}"
maxIncludeDepth=5
contextBudget=8000
contextLimit=10000
minDescriptionLength=60
. "$hookDir/include/organization-common.sh"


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
# readProjectType: prints the effective project type of the project
#########################################################################
readProjectType() {
	! [ -r "$projectDir/gradle.properties" ] && return
	projectType=$(tr -d '\r' < "$projectDir/gradle.properties" | grep -E '^[[:space:]]*projectType[[:space:]]*=' | head -n 1 | sed 's/^[^=]*=//' | tr -d '[:space:]')
	[ "$projectType" = "docker" ] && projectType="container"
	if [ "$projectType" = "quarkus" ] && [ -r "$projectDir/build.gradle" ] \
			&& grep -Eq 'io\.quarkus:quarkus-(jdbc|liquibase)' "$projectDir/build.gradle"; then
		projectType="quarkus-database"
	fi
	printf '%s' "$projectType"
}


#########################################################################
# listSkills: prints the skills of a type from all layers, resolving includes
#########################################################################
listSkills() {
	[ "$2" -gt $maxIncludeDepth ] && return
	for layer in "$agenticHome" "$parentDir" "$orgDir"; do
		[ -z "$layer" ] || ! [ -r "$layer/project-types/$1.txt" ] && continue
		tr -d '\r' < "$layer/project-types/$1.txt" | grep -Ev '^[[:space:]]*(#|$)' | while IFS= read -r entry; do
			case "$entry" in
				include\ *) listSkills "${entry#include }" $(($2 + 1)) ;;
				*) printf '%s\n' "$entry" ;;
			esac
		done
	done
}


#########################################################################
# projectTypeContext: prints the project type and its skills, if any
#########################################################################
projectTypeContext() {
	projectType=$(readProjectType)
	[ -z "$projectType" ] && return
	skills=$(listSkills "$projectType" 0 | awk '!seen[$0]++' | paste -sd, - | sed 's/,/, /g')
	[ -z "$skills" ] && return
	printf 'Project type: %s (projectType in gradle.properties). Relevant guideline skills for this project: %s. Load a skill as soon as the task touches its topic.\n' "$projectType" "$skills"
}


#########################################################################
# layerFile: prints a file ($2) of a layer ($1) with a heading ($3)
#########################################################################
layerFile() {
	[ -n "$1" ] && [ -s "$1/$2" ] || return
	printf '\n%s (%s):\n' "$3" "$1/$2"
	tr -d '\r' < "$1/$2"
	echo ""
}


#########################################################################
# layerSkills: prints the skills of a layer ($1) as "S<tab>name<tab>
# description" lines after one "L<tab>heading" line ($3), except those
# named in $2 (one name per line); the description comes from the SKILL.md
# front matter (single line, a plain or quoted value continued on indented
# lines, or a folded/literal block; blank lines inside allowed; a UTF-8
# BOM ignored), joined into one line; one awk for all
# files, as a process per skill is slow on Windows
#########################################################################
layerSkills() {
	[ -n "$1" ] || return
	layerHeading="$3 ($1/skills):"
	AGENTIC_EXCLUDED_SKILLS="$2"
	export AGENTIC_EXCLUDED_SKILLS
	layerDir=$1
	set --
	for skillFile in "$layerDir"/skills/*/SKILL.md; do
		[ -r "$skillFile" ] && set -- "$@" "$skillFile"
	done
	[ $# -gt 0 ] || return
	awk -v heading="$layerHeading" '
		function emit(skillFile, description,   name) {
			name = skillFile; sub(/\/SKILL\.md$/, "", name); sub(/.*\//, "", name)
			if (index("\n" ENVIRON["AGENTIC_EXCLUDED_SKILLS"] "\n", "\n" name "\n")) return
			if (!headed) { print "L\t" heading; headed = 1 }
			gsub(/\t/, " ", description); print "S\t" name "\t" description
		}
		function flush() {
			if (quoted) gsub(/^["\047]|["\047]$/, "", text)
			if (file != "") emit(file, text)
			file = ""; quoted = 0
		}
		function skipEmptyFiles(upTo) { # empty files have no record: list them by name
			while (nextArg < ARGC && ARGV[nextArg] != upTo) emit(ARGV[nextArg++], "")
			if (nextArg < ARGC) nextArg++
		}
		BEGIN { nextArg = 1 }
		{ sub(/\r$/, "") }
		FNR == 1 { sub(/^\357\273\277/, ""); flush(); skipEmptyFiles(FILENAME); file = FILENAME; text = ""; inBlock = 0; done = ($0 != "---"); next }
		done { next }
		$0 == "---" { done = 1; next }
		inBlock && /^[ \t]*$/ { next }
		inBlock && /^[ \t]+/ { sub(/^[ \t]+/, ""); text = text (text == "" ? "" : " ") $0; next }
		inBlock { done = 1; next }
		/^description:/ { # indented lines that follow continue the value, also a plain or quoted one
			value = $0; sub(/^description:[ \t]*/, "", value)
			inBlock = 1
			if (value ~ /^[>|][-+]?$/) next
			text = value; quoted = (value ~ /^["\047]/)
		}
		END { flush(); skipEmptyFiles("") }' "$@" 2>/dev/null
}


#########################################################################
# organizationContext: prints the rules and Definition of Done of the
# general and the organization layer, if any
#########################################################################
organizationContext() {
	[ -z "$parentDir" ] && [ -z "$orgDir" ] && return
	layerFile "$parentDir" rules.md "General rules of the organization"
	layerFile "$orgDir" rules.md "Organization rules"
	layerFile "$parentDir" definition-of-done.md "General Definition of Done of the organization (adds to the agent part of the user rules)"
	layerFile "$orgDir" definition-of-done.md "Organization Definition of Done (adds to the agent part of the user rules)"
}


#########################################################################
# skillsContext: prints the skills of the general and the organization
# layer within the budget left ($1 = characters already used): full
# descriptions if they fit, else shortened ones, else names only.
# LC_ALL=C: awk on macOS cuts by bytes, but its regular expressions stop with
# an error on a character cut in half; in C all awks work on bytes. A cut
# text is shortened to its last space, so no partial character remains
#########################################################################
skillsContext() {
	[ -z "$parentDir" ] && [ -z "$orgDir" ] && return
	orgSkillNames=""
	[ -n "$orgDir" ] && for skillFile in "$orgDir"/skills/*/SKILL.md; do
		skillName=${skillFile%/SKILL.md}
		[ -r "$skillFile" ] && orgSkillNames="$orgSkillNames${skillName##*/}
"
	done
	{
		layerSkills "$parentDir" "$orgSkillNames" "Skills of the general config"
		layerSkills "$orgDir" "" "Skills of the organization"
	} | LC_ALL=C awk -F '\t' -v budget=$((contextBudget - $1)) -v minLength=$minDescriptionLength '
		$1 == "L" { kind[++n] = "L"; text[n] = $2; next }
		$1 == "S" { kind[++n] = "S"; text[n] = $2; desc[n] = $3; skills++ }
		function entry(i, maxLength,   d) {
			d = desc[i]
			if (maxLength >= 0 && length(d) > maxLength) {
				d = substr(d, 1, maxLength - 3)
				if (!sub(/ [^ ]*$/, "", d)) d = ""
				d = (d == "" ? "" : d "...")
			}
			return "- " text[i] (maxLength == 0 || d == "" ? "" : ": " d)
		}
		function size(maxLength,   i, total) {
			total = length(intro) + 1 + length(note) + 1
			for (i = 1; i <= n; i++) total += (kind[i] == "L" ? length(text[i]) : length(entry(i, maxLength))) + 1
			return total
		}
		END {
			if (skills == 0) exit
			intro = "\nOrganization skills: they are not installed as skills; read <folder>/<name>/SKILL.md of a skill as soon as the task touches its topic (also when it is listed above)."
			note = ""; maxLength = -1
			if (size(-1) > budget) {
				note = "Descriptions are shortened to stay within the hook output limit; the SKILL.md has the full text."
				low = minLength; high = 0
				for (i = 1; i <= n; i++) if (length(desc[i]) > high) high = length(desc[i])
				if (size(low) > budget) {
					note = "Only skill names are listed to stay within the hook output limit; read the SKILL.md of a skill to see what it covers."; maxLength = 0
				} else {
					while (low < high) { mid = int((low + high + 1) / 2); if (size(mid) <= budget) low = mid; else high = mid - 1 }
					maxLength = low
				}
			}
			print intro
			if (note != "") print note
			for (i = 1; i <= n; i++) print (kind[i] == "L" ? text[i] : entry(i, maxLength))
		}'
}


#########################################################################
# jsonText: escapes stdin for use inside a JSON string
#########################################################################
jsonText() {
	awk '
		{ gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); gsub(/\t/, "\\t"); text = text (NR > 1 ? "\\n" : "") $0 }
		END { printf "%s", text }'
}


#########################################################################
# main
#########################################################################
projectDir=$(printf '%s' "${CLAUDE_PROJECT_DIR:-$PWD}" | sed 's/\\/\//g')
cat > /dev/null
optedOut && exit 0

organizationConfig=$(organizationConfigPath)
orgDir=$(organizationAgenticDir "$organizationConfig")
parentDir=$(parentAgenticDir "$organizationConfig")
context=$({ projectTypeContext; organizationContext; } | sed '/./,$!d')
skills=$(skillsContext ${#context})
context=$(printf '%s\n%s\n' "$context" "$skills" | sed '/./,$!d')
[ -z "$context" ] && exit 0

systemMessage=""
if [ ${#context} -gt $contextLimit ]; then
	warning="toolarium-agentic-engineering: the organization context has ${#context} characters, over Claude Code's limit of $contextLimit for hook output; only its first part reaches Claude. Shorten rules.md, definition-of-done.md or the skills of the organization config (see docs/organization-layer.md)."
	context="Warning: $warning Tell the user.
$context"
	systemMessage=$(printf ', "systemMessage": "%s"' "$(printf '%s' "$warning" | jsonText)")
fi
printf '{"hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": "%s"}%s}\n' "$(printf '%s' "$context" | jsonText)" "$systemMessage"
exit 0


#########################################################################
# EOF
#########################################################################
