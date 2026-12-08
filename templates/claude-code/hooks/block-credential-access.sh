#!/usr/bin/env bash

#########################################################################
#
# block-credential-access.sh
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


# Claude Code PreToolUse hook (Bash|PowerShell|Monitor): denies shell commands
# that reference credential or key files (SSH, GPG, cloud CLIs, Kubernetes,
# Docker, git/npm/pypi/gradle/maven credentials, Windows Credential Manager,
# macOS Keychain, .env files, private keys).
# Complements the Read deny rules in settings.json, which cover the file tools
# but only recognized shell commands, and the sandbox, which does not exist on
# native Windows. Text matching is a safety net, not a security boundary.
# Also denies shell commands that touch the project opt-out file
# .toolarium-agentic-engineering: only a human may change it.
# A project can switch the hook off with hooks=off in that file, but only if
# the opt-out is recorded in the Overrides table of AGENTS.md or CLAUDE.md.
# Implements docs/practices/enforce-rules-in-the-harness.md.
# Reads the hook input JSON from stdin; requires no jq.


credentialPattern='(\.ssh|\.gnupg|\.aws|\.azure|\.kube|\.password-store|\.config[/\\]+(gcloud|gh))([/\\"'"'"' ]|$)'
credentialPattern="$credentialPattern"'|\.git-credentials|(^|[/\\"'"'"' ])[._]netrc|\.npmrc|\.pypirc'
credentialPattern="$credentialPattern"'|\.docker[/\\]+config\.json|\.gradle[/\\]+gradle\.properties|\.m2[/\\]+settings(-security)?\.xml'
credentialPattern="$credentialPattern"'|\.claude[/\\]+\.credentials\.json|Library[/\\]+Keychains|Microsoft[/\\]+(Credentials|Protect)'
credentialPattern="$credentialPattern"'|id_(rsa|dsa|ecdsa|ed25519)|\.(pem|p12|pfx|jks|keystore)([^A-Za-z0-9]|$)'
envPattern='(^|[^A-Za-z0-9_.-])\.env(\.[A-Za-z0-9_-]+)?([^A-Za-z0-9_.-]|$)'


#########################################################################
# extractCommand: reads tool_input.command from the hook input
#########################################################################
extractCommand() {
	printf '%s' "$1" | grep -o '"command"[[:space:]]*:[[:space:]]*"\([^"\\]\|\\.\)*"' | head -n 1
}


#########################################################################
# optedOut: true if the project set hooks=off in .toolarium-agentic-engineering
# and recorded it in the Overrides table of AGENTS.md or CLAUDE.md
#########################################################################
optedOut() {
	projectDir=$(printf '%s' "${CLAUDE_PROJECT_DIR:-$PWD}" | sed 's/\\/\//g')
	! [ -r "$projectDir/.toolarium-agentic-engineering" ] && return 1
	tr -d '\r' < "$projectDir/.toolarium-agentic-engineering" | grep -Eq '^[[:space:]]*hooks[[:space:]]*=[[:space:]]*off[[:space:]]*$' || return 1
	cat "$projectDir/AGENTS.md" "$projectDir/CLAUDE.md" 2>/dev/null | tr -d '\r' \
		| grep -Eq '^\|[[:space:]]*[0-9]{4}-[0-9]{2}-[0-9]{2}[[:space:]]*\|.*toolarium-agentic-engineering'
}


#########################################################################
# referencesEnvFile: true if a .env file other than .env.example is named
#########################################################################
referencesEnvFile() {
	printf '%s' "$1" | grep -Eo "$envPattern" | grep -Evq '\.env\.(example|sample|template)'
}


#########################################################################
# main
#########################################################################
optedOut && exit 0
shellCommand=$(extractCommand "$(cat)")
[ -z "$shellCommand" ] && exit 0

if printf '%s' "$shellCommand" | grep -q '\.toolarium-agentic-engineering'; then
	printf '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": "Command touches the opt-out file .toolarium-agentic-engineering. Only a human may change it; ask the user."}}\n'
	exit 0
fi

matchedPath=$(printf '%s' "$shellCommand" | grep -Eo "$credentialPattern" | head -n 1)
[ -z "$matchedPath" ] && referencesEnvFile "$shellCommand" && matchedPath=".env"
[ -z "$matchedPath" ] && exit 0

matchedPath=$(printf '%s' "$matchedPath" | tr -d '"'"'"' ' | sed 's/\\/\\\\/g')
printf '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": "Command references credential or key material (%s). Credentials are never read by the agent; ask the user to provide what is needed instead."}}\n' "$matchedPath"
exit 0


#########################################################################
# EOF
#########################################################################
