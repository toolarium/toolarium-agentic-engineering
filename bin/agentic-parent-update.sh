#!/usr/bin/env bash

#########################################################################
#
# agentic-parent-update.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Fetches the general config an organization config inherits into its
# parent/ folder (default: $CB_CUSTOM_RUNTIME_CONFIG_PATH/parent), so the
# hooks and the setup find parent/agentic and parent/conf. Called from the
# organization's bin/cb-custom.sh (lifecycle hook custom-config-update-end).
# - the general config is a git repository with the same layout as an
#   organization config (agentic/, conf/); only one level, its own parent/
#   folder is ignored
# - cloned with depth 1 into a temporary folder and then swapped in; if the
#   fetch fails, the previous copy is kept
# - never fails the caller: problems are reported, the exit code is 0
#
# Usage: agentic-parent-update.sh <git-url> [<config-dir>] [--help]


[ -z "$CB_LINEHEADER" ] && CB_LINEHEADER=".: "


#########################################################################
# printUsage
#########################################################################
printUsage() {
	echo "Usage: ${0##*/} <git-url> [<config-dir>] [--help]"
	echo ""
	echo "Fetches the general config an organization config inherits into"
	echo "<config-dir>/parent (default: \$CB_CUSTOM_RUNTIME_CONFIG_PATH/parent)."
}


#########################################################################
# updateParent: clones the general config ($1) into $2/parent
#########################################################################
updateParent() {
	targetDir="$2/parent"
	updateDir="$2/parent.update"
	oldDir="$2/parent.old"
	rm -rf "$updateDir"
	if ! git clone -q --depth 1 "$1" "$updateDir" < /dev/null; then
		rm -rf "$updateDir"
		echo "${CB_LINEHEADER}Could not fetch the general config $1, keep the current one."
		return 0
	fi
	rm -rf "$updateDir/.git" "$updateDir/parent"
	rm -rf "$oldDir"
	if [ -d "$targetDir" ] && ! mv "$targetDir" "$oldDir"; then
		rm -rf "$updateDir"
		echo "${CB_LINEHEADER}Could not replace $targetDir, keep the current one."
		return 0
	fi
	if mv "$updateDir" "$targetDir"; then
		rm -rf "$oldDir"
		echo "${CB_LINEHEADER}Updated the general config in $targetDir."
	else
		[ -d "$oldDir" ] && mv "$oldDir" "$targetDir"
		rm -rf "$updateDir"
		echo "${CB_LINEHEADER}Could not replace $targetDir, keep the current one."
	fi
	return 0
}


#########################################################################
# main
#########################################################################
case "$1" in
	-h|--help) printUsage; exit 0 ;;
esac
gitUrl="$1"
configDir="${2:-$CB_CUSTOM_RUNTIME_CONFIG_PATH}"
if [ -z "$gitUrl" ]; then printUsage >&2; exit 0; fi
if [ -z "$configDir" ] || ! [ -d "$configDir" ]; then
	echo "${CB_LINEHEADER}No organization config folder found (CB_CUSTOM_RUNTIME_CONFIG_PATH), the general config is not updated." >&2
	exit 0
fi
if ! command -v git >/dev/null 2>&1; then
	echo "${CB_LINEHEADER}No git found, the general config is not updated." >&2
	exit 0
fi
updateParent "$gitUrl" "$configDir"
exit 0


#########################################################################
# EOF
#########################################################################
