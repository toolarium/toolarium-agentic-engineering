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
# Claude Code, pointing to this installation folder and, if present, to an
# organization layer (the agentic/ folder of the cb organization config,
# found via CB_CUSTOM_RUNTIME_CONFIG_PATH, or --organization <dir>):
# - ~/.claude/CLAUDE.md: a managed block importing user-setup/rules.md and
#   the organization's rules.md
# - ~/.claude/settings.json: managed permission rules (user-setup/permissions.txt
#   plus the organization's deny/ask rules), disabled auto/bypass modes,
#   the credential, override and project-type hooks, and the organization's
#   hooks.json (commands must use ${AGENTIC_ORGANIZATION_DIR})
# - ~/.claude/skills: the guideline skills of both layers (on-demand loading)
# Everything the user added themselves is kept; every changed file is
# backed up with a timestamp first. Safe to run repeatedly.
# Called by cb after installing a new version; can also be run manually.
#
# Usage: agentic-setup.sh [--claude-dir <dir>] [--organization <dir>] [--help]


[ -z "$CB_LINEHEADER" ] && CB_LINEHEADER=".: "
blockBegin="<!-- toolarium-agentic-engineering:begin (managed by agentic-setup.sh, do not edit) -->"
blockEnd="<!-- toolarium-agentic-engineering:end -->"
hookMarkers="hooks/block-credential-access.sh|hooks/check-override-recorded.sh|hooks/project-type-context.sh|hooks/data-privacy-pre-tool-use.sh|hooks/data-privacy-post-tool-use.sh"
timestamp=$(date '+%Y%m%d-%H%M%S')


#########################################################################
# printUsage
#########################################################################
printUsage() {
	echo "Usage: ${0##*/} [--claude-dir <dir>] [--organization <dir>] [--help]"
	echo ""
	echo "Installs or updates the toolarium agentic-engineering setup in the"
	echo "Claude Code user folder (default: \$CLAUDE_CONFIG_DIR or ~/.claude)."
	echo "The organization layer defaults to \$CB_CUSTOM_RUNTIME_CONFIG_PATH/agentic."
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
	[ -n "$organizationDir" ] && [ -r "$organizationDir/rules.md" ] \
		&& AGENTIC_IMPORTS="$AGENTIC_IMPORTS
$(importLine "$organizationDir/rules.md")"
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
# writeManagedRules: prints the managed rules of both layers; the
# organization may only add deny and ask rules
#########################################################################
writeManagedRules() {
	tr -d '\r' < "$agenticHome/user-setup/permissions.txt" | grep -Ev '^[[:space:]]*(#|$)'
	[ -z "$organizationDir" ] || ! [ -r "$organizationDir/permissions.txt" ] && return 0
	tr -d '\r' < "$organizationDir/permissions.txt" | grep -Ev '^[[:space:]]*(#|$)' | while IFS= read -r line; do
		case "$line" in
			deny\ *|ask\ *) printf '%s\n' "$line" ;;
			*) echo "${CB_LINEHEADER}Ignored organization rule (only deny and ask are allowed): $line" >&2 ;;
		esac
	done
	return 0
}


#########################################################################
# writeManagedHooks: prints the managed hook groups as JSON
#########################################################################
writeManagedHooks() {
	hookPath=$(printf '%s' "$agenticHome/templates/claude-code/hooks" | sed 's/\\/\\\\/g; s/"/\\"/g')
	cat <<EOF
{
  "SessionStart": [
    {
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/project-type-context.sh\\"",
          "statusMessage": "Adding project type guidelines"
        }
      ]
    }
  ],
  "PreToolUse": [
    {
      "matcher": "Bash|PowerShell|Monitor",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/block-credential-access.sh\\"",
          "statusMessage": "Checking for credential access"
        }
      ]
    },
    {
      "matcher": "Read|Edit|Write|Bash|Grep",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/data-privacy-pre-tool-use.sh\\"",
          "statusMessage": "Masking protected words"
        }
      ]
    }
  ],
  "PostToolUse": [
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
      "matcher": "Edit|Write|Bash|Grep|Glob|WebFetch|WebSearch|mcp__.*",
      "hooks": [
        {
          "type": "command",
          "command": "bash \\"$hookPath/data-privacy-post-tool-use.sh\\"",
          "statusMessage": "Masking protected words in tool output"
        }
      ]
    }
  ]
}
EOF
}


#########################################################################
# writeOrganizationHooks: prints the organization's hooks.json with
# ${AGENTIC_ORGANIZATION_DIR} replaced by the organization folder
#########################################################################
writeOrganizationHooks() {
	AGENTIC_ORGANIZATION_DIR_ESCAPED=$(printf '%s' "$organizationDir" | sed 's/\\/\\\\/g; s/"/\\"/g')
	export AGENTIC_ORGANIZATION_DIR_ESCAPED
	tr -d '\r' < "$organizationDir/hooks.json" | awk '
		{
			line = $0; out = ""
			while ((start = index(line, "${AGENTIC_ORGANIZATION_DIR}")) > 0) {
				out = out substr(line, 1, start - 1) ENVIRON["AGENTIC_ORGANIZATION_DIR_ESCAPED"]
				line = substr(line, start + length("${AGENTIC_ORGANIZATION_DIR}"))
			}
			print out line
		}'
}


#########################################################################
# previousOrganizationDir: prints the organization folder of the last run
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
	orgHooksFile=""
	newSettings=$(mktemp)
	emptySettings=$(mktemp)
	writeManagedRules > "$rulesFile"
	writeManagedHooks > "$hooksFile"
	if [ -n "$organizationDir" ] && [ -r "$organizationDir/hooks.json" ]; then
		orgHooksFile=$(mktemp)
		writeOrganizationHooks > "$orgHooksFile"
	fi

	# hooks of the previous and the current organization folder are managed
	markers="$hookMarkers"
	previousOrganization=$(previousOrganizationDir)
	[ -n "$previousOrganization" ] && markers="$markers|$previousOrganization"
	[ -n "$organizationDir" ] && markers="$markers|$organizationDir"

	currentSettings="$settingsFile"
	! [ -f "$settingsFile" ] && currentSettings="$emptySettings"
	oldManaged=""
	[ -f "$managedFile" ] && oldManaged="$managedFile"

	if ! awk -v settingsFile="$currentSettings" -v managedFile="$rulesFile" \
			-v oldManagedFile="$oldManaged" -v hooksFile="$hooksFile" -v hookMarkers="$markers" \
			-v orgHooksFile="$orgHooksFile" -v orgMarker="$organizationDir" \
			-f "$agenticHome/bin/include/settings-merge.awk" > "$newSettings"; then
		echo "${CB_LINEHEADER}Could not merge $settingsFile, nothing changed." >&2
		rm -f "$rulesFile" "$hooksFile" "$orgHooksFile" "$newSettings" "$emptySettings"
		return 1
	fi
	rm -f "$hooksFile" "$orgHooksFile" "$emptySettings"
	replaceIfChanged "$newSettings" "$settingsFile" || { rm -f "$rulesFile"; return 1; }
	mv "$rulesFile" "$managedFile"
	return 0
}


#########################################################################
# installSkills: copies the skills of both layers to <claude-dir>/skills;
# removes skills installed before that are no longer provided and never
# overwrites a skill the user created themselves
#########################################################################
installSkills() {
	skillsDir="$claudeDir/skills"
	skillsManifest="$claudeDir/toolarium-agentic-engineering.skills"
	newManifest=$(mktemp)
	installed=0; unchanged=0; removed=0
	mkdir -p "$skillsDir" || return 1

	for layer in "$agenticHome" "$organizationDir"; do
		[ -z "$layer" ] || ! [ -d "$layer/skills" ] && continue
		for skillSource in "$layer"/skills/*/; do
			skillName=$(basename "$skillSource")
			! [ -f "$skillSource/SKILL.md" ] && continue
			grep -qxF "$skillName" "$newManifest" && continue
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
# writeProperties: records the installed version and layers
#########################################################################
writeProperties() {
	{
		echo "version=$agenticVersion"
		echo "home=$agenticHome"
		echo "organization=$organizationDir"
		echo "installed=$timestamp"
	} > "$claudeDir/toolarium-agentic-engineering.properties"
}


#########################################################################
# main
#########################################################################
claudeDir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
organizationDir=""
[ -n "$CB_CUSTOM_RUNTIME_CONFIG_PATH" ] && [ -d "$CB_CUSTOM_RUNTIME_CONFIG_PATH/agentic" ] && organizationDir="$CB_CUSTOM_RUNTIME_CONFIG_PATH/agentic"
while [ $# -gt 0 ]; do
	case "$1" in
		--claude-dir) shift; claudeDir="$1" ;;
		--organization) shift; organizationDir="$1" ;;
		-h|--help) printUsage; exit 0 ;;
		*) echo "${CB_LINEHEADER}Unknown parameter: $1" >&2; printUsage; exit 1 ;;
	esac
	shift
done

agenticHome=$(absolutePath "$(dirname "$0")/..")
! [ -r "$agenticHome/VERSION" ] && echo "${CB_LINEHEADER}Invalid installation folder: $agenticHome" >&2 && exit 1
if [ -n "$organizationDir" ]; then
	! [ -d "$organizationDir" ] && echo "${CB_LINEHEADER}Organization folder not found: $organizationDir" >&2 && exit 1
	organizationDir=$(absolutePath "$organizationDir")
fi
agenticVersion=$(readVersion "$agenticHome/VERSION")
mkdir -p "$claudeDir" || exit 1

echo "${CB_LINEHEADER}Set up toolarium agentic-engineering $agenticVersion in $claudeDir"
[ -n "$organizationDir" ] && echo "${CB_LINEHEADER}Organization layer: $organizationDir"
updateSettings || exit 1
updateClaudeMd || exit 1
installSkills || exit 1
writeProperties
exit 0


#########################################################################
# EOF
#########################################################################
