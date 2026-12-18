#!/usr/bin/env bash

#########################################################################
#
# organization-common.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Shared functions of the hooks (sourced, not executed): resolves the cb
# organization config of the current project. cb selects it per project
# (git remote url, see .cb-custom-config), so it is resolved with
# cb --setenv in the project folder and cached per project; without cb,
# CB_CUSTOM_RUNTIME_CONFIG_PATH of the environment is used. An organization
# config can inherit a general config shared by several organizations: its
# cb-custom script fetches it into parent/ (bin/agentic-parent-update.sh).
# Expects: projectDir, tmpDir.


organizationCacheSeconds=28800


#########################################################################
# resolveOrganizationConfig: sets organizationConfig to the cb organization
# config of the project (once per hook run). A cache hit starts no process:
# hooks run on every tool call, and each process costs ~40 ms on Windows.
#########################################################################
resolveOrganizationConfig() {
	[ -n "${organizationConfig+set}" ] && return 0
	if ! command -v cb >/dev/null 2>&1; then organizationConfig="$CB_CUSTOM_RUNTIME_CONFIG_PATH"; return 0; fi
	pathHash=5381
	for ((position = 0; position < ${#projectDir}; position++)); do
		printf -v charCode '%d' "'${projectDir:position:1}"
		pathHash=$(( (pathHash * 33 + charCode) & 0xFFFFFFFF ))
	done
	cacheFile="$tmpDir/claude-agentic-org-$pathHash"
	if [ "${BASH_VERSINFO[0]}" -gt 4 ] || { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]}" -ge 2 ]; }; then
		printf -v now '%(%s)T' -1
	else
		now=$(date +%s)
	fi
	cachedAt=""
	organizationConfig=""
	[ -r "$cacheFile" ] && { IFS= read -r cachedAt; IFS= read -r organizationConfig; } < "$cacheFile"
	if [ -n "$cachedAt" ] && [ $((now - cachedAt)) -lt $organizationCacheSeconds ]; then return 0; fi
	organizationConfig=$(cd "$projectDir" 2>/dev/null && unset CB_CUSTOM_RUNTIME_CONFIG_PATH \
		&& . "$(command -v cb)" --setenv >/dev/null 2>&1 < /dev/null; printf '%s' "$CB_CUSTOM_RUNTIME_CONFIG_PATH")
	printf '%s\n%s\n' "$now" "$organizationConfig" > "$cacheFile"
}


#########################################################################
# organizationConfigPath: prints the cb organization config of the project
#########################################################################
organizationConfigPath() {
	resolveOrganizationConfig
	printf '%s' "$organizationConfig"
}


#########################################################################
# agenticDirOf: prints the agentic/ folder of a config folder, if there is
# one (absolute, on Windows as C:/...)
#########################################################################
agenticDirOf() {
	[ -n "$1" ] && [ -d "$1/agentic" ] && (cd "$1/agentic" 2>/dev/null && { pwd -W 2>/dev/null || pwd; })
}


#########################################################################
# organizationAgenticDir: prints the agentic/ folder of the project's
# organization config ($1, else resolved), if there is one
#########################################################################
organizationAgenticDir() {
	agenticDirOf "${1-$(organizationConfigPath)}"
}


#########################################################################
# parentAgenticDir: prints the agentic/ folder of the general config the
# project's organization config ($1, else resolved) inherits, if there is one
#########################################################################
parentAgenticDir() {
	parentOf="${1-$(organizationConfigPath)}"
	[ -n "$parentOf" ] && agenticDirOf "$parentOf/parent"
}


#########################################################################
# EOF
#########################################################################
