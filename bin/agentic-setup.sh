#!/usr/bin/env bash

#########################################################################
#
# agentic-setup.sh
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


# Installs or updates the toolarium agentic-engineering user setup for
# Claude Code, pointing to this installation folder:
# - ~/.claude/CLAUDE.md: a managed block importing user-setup/rules.md
# - ~/.claude/settings.json: managed permission rules (user-setup/permissions.txt),
#   disabled auto/bypass modes and the credential and override hooks
# Everything the user added themselves is kept; every changed file is
# backed up with a timestamp first. Safe to run repeatedly.
# Called by cb after installing a new version; can also be run manually.
#
# Usage: agentic-setup.sh [--claude-dir <dir>] [--help]


[ -z "$CB_LINEHEADER" ] && CB_LINEHEADER=".: "
blockBegin="<!-- toolarium-agentic-engineering:begin (managed by agentic-setup.sh, do not edit) -->"
blockEnd="<!-- toolarium-agentic-engineering:end -->"
hookMarkers="hooks/block-credential-access.sh|hooks/check-override-recorded.sh"
timestamp=$(date '+%Y%m%d-%H%M%S')


#########################################################################
# printUsage
#########################################################################
printUsage() {
	echo "Usage: ${0##*/} [--claude-dir <dir>] [--help]"
	echo ""
	echo "Installs or updates the toolarium agentic-engineering setup in the"
	echo "Claude Code user folder (default: \$CLAUDE_CONFIG_DIR or ~/.claude)."
}


#########################################################################
# resolveHome: prints the installation folder, on Windows as C:/...
#########################################################################
resolveHome() {
	(cd "$(dirname "$0")/.." 2>/dev/null && { pwd -W 2>/dev/null || pwd; })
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
# updateClaudeMd: writes the managed import block into CLAUDE.md
#########################################################################
updateClaudeMd() {
	claudeMd="$claudeDir/CLAUDE.md"
	rulesPath=$(printf '%s' "$agenticHome/user-setup/rules.md" | sed 's/ /\\ /g')
	newClaudeMd=$(mktemp)

	if [ -f "$claudeMd" ] && grep -qF "$blockBegin" "$claudeMd"; then
		tr -d '\r' < "$claudeMd" | awk -v begin="$blockBegin" -v end="$blockEnd" -v import="@$rulesPath" '
			$0 == begin { print; print import; skip = 1; next }
			$0 == end { skip = 0 }
			!skip { print }' > "$newClaudeMd"
	else
		{
			[ -s "$claudeMd" ] && tr -d '\r' < "$claudeMd" && echo ""
			echo "$blockBegin"
			echo "@$rulesPath"
			echo "$blockEnd"
		} > "$newClaudeMd"
	fi
	replaceIfChanged "$newClaudeMd" "$claudeMd"
}


#########################################################################
# writeManagedHooks: prints the managed hook groups as JSON
#########################################################################
writeManagedHooks() {
	hookPath=$(printf '%s' "$agenticHome/templates/claude-code/hooks" | sed 's/\\/\\\\/g; s/"/\\"/g')
	cat <<EOF
{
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
    }
  ]
}
EOF
}


#########################################################################
# updateSettings: merges managed rules and hooks into settings.json
#########################################################################
updateSettings() {
	settingsFile="$claudeDir/settings.json"
	managedFile="$claudeDir/toolarium-agentic-engineering.managed"
	hooksFile=$(mktemp)
	newSettings=$(mktemp)
	emptySettings=$(mktemp)
	writeManagedHooks > "$hooksFile"

	currentSettings="$settingsFile"
	! [ -f "$settingsFile" ] && currentSettings="$emptySettings"
	oldManaged=""
	[ -f "$managedFile" ] && oldManaged="$managedFile"

	if ! awk -v settingsFile="$currentSettings" -v managedFile="$agenticHome/user-setup/permissions.txt" \
			-v oldManagedFile="$oldManaged" -v hooksFile="$hooksFile" -v hookMarkers="$hookMarkers" \
			-f "$agenticHome/bin/include/settings-merge.awk" > "$newSettings"; then
		echo "${CB_LINEHEADER}Could not merge $settingsFile, nothing changed." >&2
		rm -f "$hooksFile" "$newSettings" "$emptySettings"
		return 1
	fi
	rm -f "$hooksFile" "$emptySettings"
	replaceIfChanged "$newSettings" "$settingsFile" || return 1
	tr -d '\r' < "$agenticHome/user-setup/permissions.txt" | grep -Ev '^[[:space:]]*(#|$)' > "$managedFile"
	return 0
}


#########################################################################
# writeProperties: records the installed version
#########################################################################
writeProperties() {
	{
		echo "version=$agenticVersion"
		echo "home=$agenticHome"
		echo "installed=$timestamp"
	} > "$claudeDir/toolarium-agentic-engineering.properties"
}


#########################################################################
# main
#########################################################################
claudeDir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
while [ $# -gt 0 ]; do
	case "$1" in
		--claude-dir) shift; claudeDir="$1" ;;
		-h|--help) printUsage; exit 0 ;;
		*) echo "${CB_LINEHEADER}Unknown parameter: $1" >&2; printUsage; exit 1 ;;
	esac
	shift
done

agenticHome=$(resolveHome)
! [ -r "$agenticHome/VERSION" ] && echo "${CB_LINEHEADER}Invalid installation folder: $agenticHome" >&2 && exit 1
agenticVersion=$(readVersion "$agenticHome/VERSION")
mkdir -p "$claudeDir" || exit 1

echo "${CB_LINEHEADER}Set up toolarium agentic-engineering $agenticVersion in $claudeDir"
updateSettings || exit 1
updateClaudeMd || exit 1
writeProperties
exit 0


#########################################################################
# EOF
#########################################################################
