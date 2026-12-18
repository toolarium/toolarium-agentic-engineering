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
#   their skills with description and path (they are read, not installed);
#   an organization skill replaces a general skill of the same name
# - switched off by hooks=off in .toolarium-agentic-engineering, only
#   together with a recorded Overrides entry
# Reads the hook input JSON from stdin; requires no jq.


hookDir=$(cd "$(dirname "$0")" 2>/dev/null && pwd)
agenticHome=$(cd "$hookDir/../../.." 2>/dev/null && pwd)
tmpDir="${TMPDIR:-/tmp}"
maxIncludeDepth=5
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
# skillDescription: prints the description of a SKILL.md front matter
# (single line or a folded/literal block)
#########################################################################
skillDescription() {
	tr -d '\r' < "$1" | awk '
		NR == 1 && $0 != "---" { exit }
		NR > 1 && $0 == "---" { exit }
		inBlock && /^[ \t]+/ { sub(/^[ \t]+/, ""); text = text (text == "" ? "" : " ") $0; next }
		inBlock { exit }
		/^description:/ {
			value = $0; sub(/^description:[ \t]*/, "", value)
			if (value ~ /^[>|][-+]?$/ || value == "") { inBlock = 1; next }
			gsub(/^["\047]|["\047]$/, "", value); text = value; exit
		}
		END { print text }'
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
# layerSkills: prints the skills of a layer ($1) as list entries, except
# those named in $2 (one name per line)
#########################################################################
layerSkills() {
	[ -n "$1" ] || return
	for skillFile in "$1"/skills/*/SKILL.md; do
		[ -r "$skillFile" ] || continue
		skillName=$(basename "$(dirname "$skillFile")")
		printf '%s\n' "$2" | grep -qxF "$skillName" && continue
		printf -- '- %s: %s (%s)\n' "$skillName" "$(skillDescription "$skillFile")" "$skillFile"
	done
}


#########################################################################
# organizationContext: prints the rules and skills of the general and the
# organization layer, if any
#########################################################################
organizationContext() {
	[ -z "$parentDir" ] && [ -z "$orgDir" ] && return
	layerFile "$parentDir" rules.md "General rules of the organization"
	layerFile "$orgDir" rules.md "Organization rules"
	layerFile "$parentDir" definition-of-done.md "General Definition of Done of the organization (adds to the agent part of the user rules)"
	layerFile "$orgDir" definition-of-done.md "Organization Definition of Done (adds to the agent part of the user rules)"
	orgSkillNames=""
	[ -n "$orgDir" ] && for skillFile in "$orgDir"/skills/*/SKILL.md; do
		[ -r "$skillFile" ] && orgSkillNames="$orgSkillNames$(basename "$(dirname "$skillFile")")
"
	done
	skillList="$(layerSkills "$parentDir" "$orgSkillNames"; layerSkills "$orgDir" "")"
	[ -z "$skillList" ] && return
	skillList="$skillList
"
	printf '\nOrganization skills: they are not installed as skills; read the SKILL.md of a skill as soon as the task touches its topic (also when it is listed above):\n%s' "$skillList"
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
[ -z "$context" ] && exit 0

printf '{"hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": "%s"}}\n' "$(printf '%s' "$context" | jsonText)"
exit 0


#########################################################################
# EOF
#########################################################################
