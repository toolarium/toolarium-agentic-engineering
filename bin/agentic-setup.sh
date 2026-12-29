#!/usr/bin/env bash

#########################################################################
#
# agentic-setup.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Installs or updates the toolarium agentic-engineering user setup for
# Claude Code, pointing to this installation folder:
# - ~/.claude/CLAUDE.md: a managed block importing user-setup/rules.md
# - ~/.claude/settings.json: managed permission rules (user-setup/permissions.txt
#   plus the deny/ask rules of all organization configs found), disabled
#   auto/bypass modes, the credential, git-write, gradle, project-boundary, override,
#   project-type, data-privacy and organization-hooks hooks
# - ~/.claude/skills: the guideline skills (on-demand loading)
# - ~/.claude/agents: the subagents of user-setup/agents (e.g. the reviewer)
# The organization layer (rules, skills, project types, hooks) is not
# installed: the hooks resolve it per project at runtime. Only the deny/ask
# rules can't be switched per project; the rules of every organization
# config's agentic/permissions.txt are combined (CB_CUSTOM_RUNTIME_CONFIG_PATH,
# the current version of every config in ~/.common-build/conf and
# --organization <dir>), each with the general config it inherits
# (parent/agentic).
# Everything the user added themselves is kept; every changed file is
# backed up with a timestamp first. Safe to run repeatedly.
# Called by cb after installing a new version; can also be run manually.
#
# Usage: agentic-setup.sh [--claude-dir <dir>] [--organization <dir>]... [--reviewer-model <model>] [--fixer-model <model>] [--help]


[ -z "$CB_LINEHEADER" ] && CB_LINEHEADER=".: "
blockBegin="<!-- toolarium-agentic-engineering:begin (managed by agentic-setup.sh, do not edit) -->"
blockEnd="<!-- toolarium-agentic-engineering:end -->"
hookMarkers="hooks/block-credential-access.sh|hooks/block-git-write.sh|hooks/block-gradle.sh|hooks/check-temp-script.sh|hooks/check-project-boundary.sh|hooks/check-override-recorded.sh|hooks/project-type-context.sh|hooks/data-privacy-pre-tool-use.sh|hooks/data-privacy-post-tool-use.sh|hooks/organization-hooks.sh"
timestamp=$(date '+%Y%m%d-%H%M%S')


#########################################################################
# printUsage
#########################################################################
printUsage() {
	echo "Usage: ${0##*/} [--claude-dir <dir>] [--organization <dir>]... [--reviewer-model <model>] [--fixer-model <model>] [--help]"
	echo ""
	echo "Installs or updates the toolarium agentic-engineering setup in the"
	echo "Claude Code user folder (default: \$CLAUDE_CONFIG_DIR or ~/.claude)."
	echo "--organization adds the deny/ask rules of an organization agentic/"
	echo "folder to those of the organization configs found automatically."
	echo "--reviewer-model and --fixer-model set the model of the reviewer and"
	echo "the fixer subagent (inherit, sonnet, opus, haiku or a model ID; default"
	echo "inherit); they are kept for later runs until changed."
}


#########################################################################
# absolutePath: prints the absolute path of a folder, on Windows as C:/...
#########################################################################
absolutePath() {
	(cd "$1" 2>/dev/null && { pwd -W 2>/dev/null || pwd; })
}


#########################################################################
# readVersion: prints the version from the VERSION file
#########################################################################
readVersion() {
	tr -d '\r' < "$1" | awk -F= '
		{ gsub(/[ \t]/, "", $1); gsub(/^[ \t]+|[ \t]+$/, "", $2); value[$1] = $2 }
		END {
			version = value["major.number"] "." value["minor.number"] "." value["revision.number"]
			if (value["qualifier"] != "") version = version "-" value["qualifier"]
			print version
		}'
}


#########################################################################
# backupFile: copies a file to <file>.<timestamp>.bak
#########################################################################
backupFile() {
	! [ -f "$1" ] && return 0
	cp "$1" "$1.$timestamp.bak" && echo "${CB_LINEHEADER}Backup: $1.$timestamp.bak"
}


#########################################################################
# replaceIfChanged: moves a new file in place if it differs, with backup
#########################################################################
replaceIfChanged() {
	newFile="$1"
	targetFile="$2"
	if [ -f "$targetFile" ] && cmp -s "$newFile" "$targetFile"; then
		rm -f "$newFile"
		echo "${CB_LINEHEADER}Unchanged: $targetFile"
		return 0
	fi
	backupFile "$targetFile" || return 1
	mv "$newFile" "$targetFile" && echo "${CB_LINEHEADER}Updated: $targetFile"
}


#########################################################################
# importLine: prints the CLAUDE.md import line for a file (spaces escaped)
#########################################################################
importLine() {
	printf '@%s\n' "$(printf '%s' "$1" | sed 's/ /\\ /g')"
}


#########################################################################
# updateClaudeMd: writes the managed import block into CLAUDE.md
#########################################################################
updateClaudeMd() {
	claudeMd="$claudeDir/CLAUDE.md"
	newClaudeMd=$(mktemp)
	AGENTIC_IMPORTS=$(importLine "$agenticHome/user-setup/rules.md")
	export AGENTIC_IMPORTS

	if [ -f "$claudeMd" ] && grep -qF "$blockBegin" "$claudeMd"; then
		tr -d '\r' < "$claudeMd" | awk -v begin="$blockBegin" -v end="$blockEnd" '
			$0 == begin { print; print ENVIRON["AGENTIC_IMPORTS"]; skip = 1; next }
			$0 == end { skip = 0 }
			!skip { print }' > "$newClaudeMd"
	else
		{
			[ -s "$claudeMd" ] && tr -d '\r' < "$claudeMd" && echo ""
			echo "$blockBegin"
			printf '%s\n' "$AGENTIC_IMPORTS"
			echo "$blockEnd"
		} > "$newClaudeMd"
	fi
	replaceIfChanged "$newClaudeMd" "$claudeMd"
}


#########################################################################
# currentConfigVersion: prints the folder of the version cb currently uses
# of a cb config folder ($1): the version of the newest <date>.tsp, else
# version= of lastCheck.properties (older versions stay on disk)
#########################################################################
currentConfigVersion() {
	tspFile=""
	for file in "$1"/*.tsp; do [ -f "$file" ] && tspFile="$file"; done
	if [ -n "$tspFile" ]; then
		version=$(tr -d '\r' < "$tspFile" | awk 'NR == 1 { print $1 }')
	elif [ -f "$1/lastCheck.properties" ]; then
		version=$(tr -d '\r' < "$1/lastCheck.properties" | sed -n 's/^version=//p' | head -n 1)
	else
		return 0
	fi
	[ -n "$version" ] && [ -d "$1/$version" ] && printf '%s\n' "$1/$version"
}


#########################################################################
# findOrganizationDirs: prints the agentic/ folders of all organization
# configs found and of the general configs they inherit (parent/agentic),
# one absolute path per line, without duplicates
#########################################################################
findOrganizationDirs() {
	{
		printf '%s\n' "$organizationDirs" | while IFS= read -r dir; do
			[ -n "$dir" ] && printf '%s\n%s\n' "$dir" "$dir/../parent/agentic"
		done
		{
			[ -n "$CB_CUSTOM_RUNTIME_CONFIG_PATH" ] && printf '%s\n' "$CB_CUSTOM_RUNTIME_CONFIG_PATH"
			for config in "$HOME/.common-build/conf"/*/; do
				[ -d "$config" ] && currentConfigVersion "${config%/}"
			done
		} | while IFS= read -r configDir; do
			printf '%s\n%s\n' "$configDir/agentic" "$configDir/parent/agentic"
		done
	} | while IFS= read -r dir; do
		[ -n "$dir" ] && [ -d "$dir" ] && absolutePath "$dir"
	done | awk '!seen[$0]++'
}


#########################################################################
# writeManagedRules: prints the managed rules: the base rules plus the
# deny and ask rules of all organization configs (other rules are ignored)
#########################################################################
writeManagedRules() {
	{
		tr -d '\r' < "$agenticHome/user-setup/permissions.txt" | grep -Ev '^[[:space:]]*(#|$)'
		printf '%s\n' "$foundOrganizationDirs" | while IFS= read -r orgDir; do
			[ -n "$orgDir" ] && [ -r "$orgDir/permissions.txt" ] || continue
			tr -d '\r' < "$orgDir/permissions.txt" | grep -Ev '^[[:space:]]*(#|$)' | while IFS= read -r line; do
				case "$line" in
					deny\ *|ask\ *) printf '%s\n' "$line" ;;
					*) echo "${CB_LINEHEADER}Ignored organization rule (only deny and ask are allowed): $line" >&2 ;;
				esac
			done
		done
	} | awk '!seen[$0]++'
	return 0
}


#########################################################################
# writeManagedHooks: prints the managed hook groups as JSON
#########################################################################
writeManagedHooks() {
	hookPath=$(printf '%s' "$agenticHome/templates/claude-code/hooks" | sed 's/\\/\\\\/g; s/"/\\"/g')
	boundaryTools="Read|Edit|Write|NotebookEdit|Grep|Glob|Bash|PowerShell|Monitor"
	cat <<EOF
{
  "SessionStart": [
    {
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/project-type-context.sh\\"",
          "statusMessage": "Adding project type and organization guidelines"
        }
      ]
    },
    {
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/organization-hooks.sh\\" SessionStart"
        }
      ]
    }
  ],
  "UserPromptSubmit": [
    {
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/organization-hooks.sh\\" UserPromptSubmit"
        }
      ]
    }
  ],
  "PreToolUse": [
    {
      "matcher": "*",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/organization-hooks.sh\\" PreToolUse"
        }
      ]
    },
    {
      "matcher": "Bash|PowerShell|Monitor",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/block-credential-access.sh\\"",
          "statusMessage": "Checking for credential access"
        },
        {
          "type": "command",
          "command": "bash \\"$hookPath/block-git-write.sh\\"",
          "statusMessage": "Checking for git commit, push and stash"
        },
        {
          "type": "command",
          "command": "bash \\"$hookPath/block-gradle.sh\\"",
          "statusMessage": "Checking for gradlew and gradle"
        }
      ]
    },
    {
      "matcher": "Bash",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/check-temp-script.sh\\"",
          "statusMessage": "Checking script in the temp work folder"
        }
      ]
    },
    {
      "matcher": "$boundaryTools",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/check-project-boundary.sh\\"",
          "onFailure": "block",
          "statusMessage": "Checking project boundary"
        }
      ]
    },
    {
      "matcher": "Read|Edit|Write|Bash|PowerShell|Monitor|Grep",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/data-privacy-pre-tool-use.sh\\"",
          "statusMessage": "Masking protected words"
        }
      ]
    }
  ],
  "PostToolUseFailure": [
    {
      "matcher": "$boundaryTools",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/check-project-boundary.sh\\""
        }
      ]
    }
  ],
  "PostToolUse": [
    {
      "matcher": "$boundaryTools",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/check-project-boundary.sh\\""
        }
      ]
    },
    {
      "matcher": "Edit|Write",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/check-override-recorded.sh\\"",
          "statusMessage": "Checking override is recorded"
        }
      ]
    },
    {
      "matcher": "Edit|Write|Bash|PowerShell|Monitor|Grep|Glob|WebFetch|WebSearch|mcp__.*",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/data-privacy-post-tool-use.sh\\"",
          "statusMessage": "Masking protected words in tool output"
        }
      ]
    },
    {
      "matcher": "*",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/organization-hooks.sh\\" PostToolUse"
        }
      ]
    }
  ],
  "Stop": [
    {
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/organization-hooks.sh\\" Stop"
        }
      ]
    }
  ]
}
EOF
}


#########################################################################
# previousOrganizationDir: prints the organization folder that earlier
# setups recorded (organization=), so the hooks they registered for it
# can be removed
#########################################################################
previousOrganizationDir() {
	[ -r "$claudeDir/toolarium-agentic-engineering.properties" ] \
		&& tr -d '\r' < "$claudeDir/toolarium-agentic-engineering.properties" | grep '^organization=' | cut -d= -f2-
}


#########################################################################
# updateSettings: merges managed rules and hooks into settings.json
#########################################################################
updateSettings() {
	settingsFile="$claudeDir/settings.json"
	managedFile="$claudeDir/toolarium-agentic-engineering.managed"
	rulesFile=$(mktemp)
	hooksFile=$(mktemp)
	newSettings=$(mktemp)
	emptySettings=$(mktemp)
	writeManagedRules > "$rulesFile"
	writeManagedHooks > "$hooksFile"

	# migration: hooks an earlier version registered for an organization
	markers="$hookMarkers"
	previousOrganization=$(previousOrganizationDir)
	[ -n "$previousOrganization" ] && markers="$markers|$previousOrganization"

	currentSettings="$settingsFile"
	! [ -f "$settingsFile" ] && currentSettings="$emptySettings"
	oldManaged=""
	[ -f "$managedFile" ] && oldManaged="$managedFile"

	if ! awk -v scriptName=settings-merge -v settingsFile="$currentSettings" -v managedFile="$rulesFile" \
			-v oldManagedFile="$oldManaged" -v hooksFile="$hooksFile" -v hookMarkers="$markers" \
			-f "$agenticHome/bin/include/json.awk" -f "$agenticHome/bin/include/settings-merge.awk" > "$newSettings"; then
		echo "${CB_LINEHEADER}Could not merge $settingsFile, nothing changed." >&2
		rm -f "$rulesFile" "$hooksFile" "$newSettings" "$emptySettings"
		return 1
	fi
	rm -f "$hooksFile" "$emptySettings"
	replaceIfChanged "$newSettings" "$settingsFile" || { rm -f "$rulesFile"; return 1; }
	mv "$rulesFile" "$managedFile"
	return 0
}


#########################################################################
# installSkills: copies the guideline skills to <claude-dir>/skills;
# removes skills installed before that are no longer provided (also
# organization skills of earlier versions) and never overwrites a skill
# the user created themselves
#########################################################################
installSkills() {
	skillsDir="$claudeDir/skills"
	skillsManifest="$claudeDir/toolarium-agentic-engineering.skills"
	newManifest=$(mktemp)
	installed=0; unchanged=0; removed=0
	mkdir -p "$skillsDir" || return 1

	for skillSource in "$agenticHome"/skills/*/; do
		skillName=$(basename "$skillSource")
		! [ -f "$skillSource/SKILL.md" ] && continue
		if [ -e "$skillsDir/$skillName" ] && ! grep -qxF "$skillName" "$skillsManifest" 2>/dev/null; then
			echo "${CB_LINEHEADER}Skipped skill $skillName: a skill with this name already exists and is not managed by the setup." >&2
			continue
		fi
		echo "$skillName" >> "$newManifest"
		if [ -d "$skillsDir/$skillName" ] && diff -r -q "$skillSource" "$skillsDir/$skillName" > /dev/null 2>&1; then
			unchanged=$((unchanged + 1))
			continue
		fi
		rm -rf "${skillsDir:?}/$skillName" && cp -r "$skillSource" "$skillsDir/$skillName" || return 1
		installed=$((installed + 1))
	done

	if [ -f "$skillsManifest" ]; then
		while IFS= read -r skillName; do
			[ -z "$skillName" ] || grep -qxF "$skillName" "$newManifest" && continue
			rm -rf "${skillsDir:?}/$skillName" && removed=$((removed + 1))
		done < "$skillsManifest"
	fi
	mv "$newManifest" "$skillsManifest"
	echo "${CB_LINEHEADER}Skills in $skillsDir: $installed installed or updated, $unchanged unchanged, $removed removed"
}


#########################################################################
# installAgents: copies the subagents (user-setup/agents/*.md) to
# <claude-dir>/agents; removes agents installed before that are no longer
# provided and never overwrites an agent the user created themselves
#########################################################################
installAgents() {
	agentsDir="$claudeDir/agents"
	agentsManifest="$claudeDir/toolarium-agentic-engineering.agents"
	newManifest=$(mktemp)
	installed=0; unchanged=0; removed=0
	mkdir -p "$agentsDir" || return 1

	modelFile=$(mktemp)
	for agentSource in "$agenticHome"/user-setup/agents/*.md; do
		[ -f "$agentSource" ] || continue
		agentFile=$(basename "$agentSource")
		case "$agentFile" in
			reviewer.md) agentModel="$reviewerModel" ;;
			fixer.md) agentModel="$fixerModel" ;;
			*) agentModel="inherit" ;;
		esac
		if [ "$agentModel" != "inherit" ]; then
			# pure bash, not sed: Git Bash's sed drops the CRs of a CRLF checkout
			while IFS= read -r line || [ -n "$line" ]; do
				case "$line" in
					"model: "*$'\r') printf 'model: %s\r\n' "$agentModel" ;;
					"model: "*) printf 'model: %s\n' "$agentModel" ;;
					*) printf '%s\n' "$line" ;;
				esac
			done < "$agentSource" > "$modelFile"
			agentSource="$modelFile"
		fi
		if [ -e "$agentsDir/$agentFile" ] && ! grep -qxF "$agentFile" "$agentsManifest" 2>/dev/null; then
			echo "${CB_LINEHEADER}Skipped agent $agentFile: an agent with this name already exists and is not managed by the setup." >&2
			continue
		fi
		echo "$agentFile" >> "$newManifest"
		if cmp -s "$agentSource" "$agentsDir/$agentFile"; then
			unchanged=$((unchanged + 1))
			continue
		fi
		cp "$agentSource" "$agentsDir/$agentFile" || return 1
		installed=$((installed + 1))
	done

	if [ -f "$agentsManifest" ]; then
		while IFS= read -r agentFile; do
			[ -z "$agentFile" ] || grep -qxF "$agentFile" "$newManifest" && continue
			rm -f "${agentsDir:?}/$agentFile" && removed=$((removed + 1))
		done < "$agentsManifest"
	fi
	rm -f "$modelFile"
	mv "$newManifest" "$agentsManifest"
	echo "${CB_LINEHEADER}Agents in $agentsDir: $installed installed or updated, $unchanged unchanged, $removed removed"
}


#########################################################################
# writeProperties: records the installed version and folder
#########################################################################
writeProperties() {
	{
		echo "version=$agenticVersion"
		echo "home=$agenticHome"
		echo "installed=$timestamp"
		echo "reviewerModel=$reviewerModel"
		echo "fixerModel=$fixerModel"
	} > "$claudeDir/toolarium-agentic-engineering.properties"
}


#########################################################################
# main
#########################################################################
claudeDir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
organizationDirs=""
reviewerModel=""
fixerModel=""
while [ $# -gt 0 ]; do
	case "$1" in
		--claude-dir) shift; claudeDir="$1" ;;
		--reviewer-model) shift
			! printf '%s' "$1" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9.-]*$' \
				&& echo "${CB_LINEHEADER}Invalid reviewer model: $1 (e.g. inherit, sonnet, opus, haiku or a model ID)" >&2 && exit 1
			reviewerModel="$1" ;;
		--fixer-model) shift
			! printf '%s' "$1" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9.-]*$' \
				&& echo "${CB_LINEHEADER}Invalid fixer model: $1 (e.g. inherit, sonnet, opus, haiku or a model ID)" >&2 && exit 1
			fixerModel="$1" ;;
		--organization) shift
			! [ -d "$1" ] && echo "${CB_LINEHEADER}Organization folder not found: $1" >&2 && exit 1
			organizationDirs="$organizationDirs$1
" ;;
		-h|--help) printUsage; exit 0 ;;
		*) echo "${CB_LINEHEADER}Unknown parameter: $1" >&2; printUsage; exit 1 ;;
	esac
	shift
done

agenticHome=$(absolutePath "$(dirname "$0")/..")
! [ -r "$agenticHome/VERSION" ] && echo "${CB_LINEHEADER}Invalid installation folder: $agenticHome" >&2 && exit 1
agenticVersion=$(readVersion "$agenticHome/VERSION")
mkdir -p "$claudeDir" || exit 1
[ -z "$reviewerModel" ] && [ -r "$claudeDir/toolarium-agentic-engineering.properties" ] \
	&& reviewerModel=$(tr -d '\r' < "$claudeDir/toolarium-agentic-engineering.properties" | sed -n 's/^reviewerModel=//p' | head -n 1)
[ -z "$reviewerModel" ] && reviewerModel="inherit"
[ -z "$fixerModel" ] && [ -r "$claudeDir/toolarium-agentic-engineering.properties" ] \
	&& fixerModel=$(tr -d '\r' < "$claudeDir/toolarium-agentic-engineering.properties" | sed -n 's/^fixerModel=//p' | head -n 1)
[ -z "$fixerModel" ] && fixerModel="inherit"
foundOrganizationDirs=$(findOrganizationDirs)

echo "${CB_LINEHEADER}Set up toolarium agentic-engineering $agenticVersion in $claudeDir"
printf '%s\n' "$foundOrganizationDirs" | while IFS= read -r orgDir; do
	[ -n "$orgDir" ] && echo "${CB_LINEHEADER}Organization deny/ask rules from: $orgDir"
done
updateSettings || exit 1
updateClaudeMd || exit 1
installSkills || exit 1
installAgents || exit 1
writeProperties
exit 0


#########################################################################
# EOF
#########################################################################
