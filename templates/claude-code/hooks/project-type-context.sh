#!/usr/bin/env bash

#########################################################################
#
# project-type-context.sh
#
# Copyright by toolarium, all rights reserved.
#
# This file is part of the toolarium agentic-engineering.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
#########################################################################


# Claude Code SessionStart hook: reads projectType from gradle.properties
# and adds the short list of relevant guideline skills to the session
# context (no project file is changed; the skills load only when needed).
# - quarkus with quarkus-jdbc or quarkus-liquibase in build.gradle is
#   treated as quarkus-database; the deprecated type docker as container
# - lists: <home>/project-types/<type>.txt, plus the organization layer
#   <organization>/project-types/<type>.txt; "include <type>" reuses a list
# - the organization folder comes from AGENTIC_ORGANIZATION_DIR or the
#   organization= entry written by agentic-setup.sh
# - switched off by hooks=off in .toolarium-agentic-engineering, only
#   together with a recorded Overrides entry
# Reads the hook input JSON from stdin; requires no jq.


agenticHome=$(cd "$(dirname "$0")/../../.." 2>/dev/null && pwd)
claudeDir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
maxIncludeDepth=5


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
# organizationDir: prints the organization layer folder, if any
#########################################################################
organizationDir() {
	orgDir="$AGENTIC_ORGANIZATION_DIR"
	[ -z "$orgDir" ] && [ -r "$claudeDir/toolarium-agentic-engineering.properties" ] \
		&& orgDir=$(tr -d '\r' < "$claudeDir/toolarium-agentic-engineering.properties" | grep '^organization=' | cut -d= -f2-)
	[ -n "$orgDir" ] && [ -d "$orgDir" ] && printf '%s' "$orgDir"
}


#########################################################################
# listSkills: prints the skills of a type from all layers, resolving includes
#########################################################################
listSkills() {
	[ "$2" -gt $maxIncludeDepth ] && return
	for layer in "$agenticHome" "$orgDir"; do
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
# main
#########################################################################
projectDir=$(printf '%s' "${CLAUDE_PROJECT_DIR:-$PWD}" | sed 's/\\/\//g')
cat > /dev/null
optedOut && exit 0

projectType=$(readProjectType)
[ -z "$projectType" ] && exit 0
orgDir=$(organizationDir)

skills=$(listSkills "$projectType" 0 | awk '!seen[$0]++' | paste -sd, - | sed 's/,/, /g')
[ -z "$skills" ] && exit 0

context="Project type: $projectType (projectType in gradle.properties). Relevant guideline skills for this project: $skills. Load a skill as soon as the task touches its topic."
context=$(printf '%s' "$context" | sed 's/\\/\\\\/g; s/"/\\"/g')
printf '{"hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": "%s"}}\n' "$context"
exit 0


#########################################################################
# EOF
#########################################################################
