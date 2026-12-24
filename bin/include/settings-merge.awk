#########################################################################
#
# settings-merge.awk
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Merges the managed permission rules and hooks into a Claude Code
# settings.json and prints the result (2-space indented JSON) to stdout.
# Everything the user added themselves is kept. Needs json.awk:
# awk -f json.awk -f settings-merge.awk
#
# Variables (-v):
# - settingsFile:   current settings.json (may be missing or empty)
# - managedFile:    managed rules, one per line: <allow|deny|ask> <rule>
# - oldManagedFile: rules managed by the previous run (may be missing)
# - hooksFile:      JSON object {"<event>": [<hook groups>], ...}
# - hookMarkers:    |-separated strings identifying managed hook groups
# Exit code 2 and a message on stderr if a file is not valid JSON.


#########################################################################
# managed rules
#########################################################################
function readRules(fileName, prefix,   line, list, rule) {
	while ((getline line < fileName) > 0) {
		sub(/\r$/, "", line)
		if (line ~ /^[ \t]*(#|$)/) continue
		list = line
		sub(/[ \t].*$/, "", list)
		rule = line
		sub(/^[^ \t]+[ \t]+/, "", rule)
		ruleCount[prefix, list]++
		ruleText[prefix, list, ruleCount[prefix, list]] = jsonString(rule)
		ruleSet[prefix, list, jsonString(rule)] = 1
	}
	close(fileName)
}

function mergeRules(permissionsId, list,   arrayId, i, raw, child) {
	if (!ruleCount["new", list] && !findKey(permissionsId, list)) return
	arrayId = ensureChild(permissionsId, list, "a")
	delete keep
	for (i = 1; i <= childCount[arrayId]; i++) {
		raw = rawValue[childNode[arrayId, i]]
		keep[i] = !(("old", list, raw) in ruleSet) && !(("new", list, raw) in ruleSet)
	}
	keepChildren(arrayId)
	for (i = 1; i <= ruleCount["new", list]; i++) {
		child = newNode("p")
		rawValue[child] = ruleText["new", list, i]
		appendChild(arrayId, "", child)
	}
}

#########################################################################
# managed hooks
#########################################################################
function isManagedHook(id,   serialized, i) {
	serialized = serialize(id, 0)
	for (i = 1; i <= markerCount; i++) if (index(serialized, markers[i])) return 1
	return 0
}

function mergeHooks(rootId, managedHooksId,   hooksId, i, j, eventName, eventId, managedEventId) {
	hooksId = ensureChild(rootId, "hooks", "o")
	for (i = 1; i <= childCount[hooksId]; i++) {
		eventId = childNode[hooksId, i]
		if (nodeType[eventId] != "a") continue
		delete keep
		for (j = 1; j <= childCount[eventId]; j++) keep[j] = !isManagedHook(childNode[eventId, j])
		keepChildren(eventId)
	}
	for (i = 1; i <= childCount[managedHooksId]; i++) {
		eventName = childKey[managedHooksId, i]
		gsub(/^"|"$/, "", eventName)
		managedEventId = childNode[managedHooksId, i]
		eventId = ensureChild(hooksId, eventName, "a")
		for (j = 1; j <= childCount[managedEventId]; j++) appendChild(eventId, "", childNode[managedEventId, j])
	}
}

#########################################################################
# main
#########################################################################
BEGIN {
	markerCount = split(hookMarkers, markers, "|")
	readRules(managedFile, "new")
	if (oldManagedFile != "") readRules(oldManagedFile, "old")

	managedHooksId = parseJson(readFile(hooksFile))
	if (nodeType[managedHooksId] != "o") fail("managed hooks must be a JSON object")

	rootId = parseJson(readFile(settingsFile))
	if (nodeType[rootId] != "o") fail("settings.json must contain a JSON object")

	permissionsId = ensureChild(rootId, "permissions", "o")
	setPrimitive(permissionsId, "disableBypassPermissionsMode", "\"disable\"")
	setPrimitive(permissionsId, "disableAutoMode", "\"disable\"")
	# no agent attribution in commits and pull requests: only the user is the author
	attributionId = ensureChild(rootId, "attribution", "o")
	setPrimitive(attributionId, "commit", "\"\"")
	setPrimitive(attributionId, "pr", "\"\"")
	mergeRules(permissionsId, "allow")
	mergeRules(permissionsId, "ask")
	mergeRules(permissionsId, "deny")
	mergeHooks(rootId, managedHooksId)

	print serialize(rootId, 0)
}


#########################################################################
# EOF
#########################################################################
