#########################################################################
#
# settings-merge.awk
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


# Merges the managed permission rules and hooks into a Claude Code
# settings.json and prints the result (2-space indented JSON) to stdout.
# Everything the user added themselves is kept.
#
# Variables (-v):
# - settingsFile:   current settings.json (may be missing or empty)
# - managedFile:    managed rules, one per line: <deny|ask> <rule>
# - oldManagedFile: rules managed by the previous run (may be missing)
# - hooksFile:      JSON object {"<event>": [<hook groups>], ...}
# - orgHooksFile:   organization hooks in the same format (optional); only
#                   groups containing orgMarker (the organization folder)
#                   are added, others are skipped with a warning
# - orgMarker:      the organization folder, as substituted into its hooks
# - hookMarkers:    |-separated strings identifying managed hook groups
# Exit code 2 and a message on stderr if a file is not valid JSON.


#########################################################################
# error handling and file helpers
#########################################################################
function fail(message) {
	print "settings-merge: " message > "/dev/stderr"
	failed = 1
	exit 2
}

function readFile(fileName,   line, content) {
	content = ""
	while ((getline line < fileName) > 0) content = content line "\n"
	close(fileName)
	return content
}

function spaces(count,   result) {
	result = ""
	while (count-- > 0) result = result " "
	return result
}

function jsonString(text) {
	gsub(/\\/, "\\\\", text)
	gsub(/"/, "\\\"", text)
	return "\"" text "\""
}


#########################################################################
# JSON parser: nodes are objects (o), arrays (a) or primitives (p);
# primitives keep their raw JSON text
#########################################################################
function skipSpace(   c) {
	while (pos <= textLength) {
		c = substr(text, pos, 1)
		if (c != " " && c != "\t" && c != "\n" && c != "\r") return
		pos++
	}
}

function parseString(   result, c) {
	result = "\""
	pos++
	while (pos <= textLength) {
		c = substr(text, pos, 1)
		if (c == "\\") { result = result substr(text, pos, 2); pos += 2; continue }
		result = result c
		pos++
		if (c == "\"") return result
	}
	fail("unterminated string")
}

function parseValue(   id, c, name, child, token) {
	skipSpace()
	c = substr(text, pos, 1)
	if (c == "{" || c == "[") {
		id = ++nodeCount
		nodeType[id] = (c == "{") ? "o" : "a"
		childCount[id] = 0
		pos++
		skipSpace()
		if (substr(text, pos, 1) == ((c == "{") ? "}" : "]")) { pos++; return id }
		while (1) {
			name = ""
			if (nodeType[id] == "o") {
				skipSpace()
				if (substr(text, pos, 1) != "\"") fail("expected a key at position " pos)
				name = parseString()
				skipSpace()
				if (substr(text, pos, 1) != ":") fail("expected ':' at position " pos)
				pos++
			}
			child = parseValue()
			childCount[id]++
			childKey[id, childCount[id]] = name
			childNode[id, childCount[id]] = child
			skipSpace()
			c = substr(text, pos, 1)
			pos++
			if (c == ",") continue
			if (c == "}" && nodeType[id] == "o") return id
			if (c == "]" && nodeType[id] == "a") return id
			fail("expected ',' or end of " ((nodeType[id] == "o") ? "object" : "array") " at position " (pos - 1))
		}
	}
	id = ++nodeCount
	nodeType[id] = "p"
	if (c == "\"") { rawValue[id] = parseString(); return id }
	token = ""
	while (pos <= textLength) {
		c = substr(text, pos, 1)
		if (index(",}] \t\n\r", c)) break
		token = token c
		pos++
	}
	if (token == "") fail("unexpected character at position " pos)
	rawValue[id] = token
	return id
}

function parseJson(content,   root) {
	text = content
	textLength = length(text)
	pos = 1
	skipSpace()
	if (pos > textLength) { text = "{}"; textLength = 2; pos = 1 }
	root = parseValue()
	skipSpace()
	if (pos <= textLength) fail("unexpected content after JSON at position " pos)
	return root
}


#########################################################################
# node helpers
#########################################################################
function findKey(objectId, name,   i) {
	for (i = 1; i <= childCount[objectId]; i++) if (childKey[objectId, i] == jsonString(name)) return i
	return 0
}

function newNode(type,   id) {
	id = ++nodeCount
	nodeType[id] = type
	childCount[id] = 0
	return id
}

function appendChild(parentId, name, child) {
	childCount[parentId]++
	childKey[parentId, childCount[parentId]] = (name == "") ? "" : jsonString(name)
	childNode[parentId, childCount[parentId]] = child
}

function ensureChild(objectId, name, type,   index1, child) {
	index1 = findKey(objectId, name)
	if (index1) {
		child = childNode[objectId, index1]
		if (nodeType[child] != type) fail("\"" name "\" has an unexpected type")
		return child
	}
	child = newNode(type)
	appendChild(objectId, name, child)
	return child
}

function setPrimitive(objectId, name, raw,   index1, child) {
	child = newNode("p")
	rawValue[child] = raw
	index1 = findKey(objectId, name)
	if (index1) childNode[objectId, index1] = child
	else appendChild(objectId, name, child)
}

function keepChildren(arrayId,   i, kept) {
	kept = 0
	for (i = 1; i <= childCount[arrayId]; i++) {
		if (!keep[i]) continue
		kept++
		childKey[arrayId, kept] = childKey[arrayId, i]
		childNode[arrayId, kept] = childNode[arrayId, i]
	}
	childCount[arrayId] = kept
}


#########################################################################
# serializer
#########################################################################
function serialize(id, indent,   result, i, open, close1) {
	if (nodeType[id] == "p") return rawValue[id]
	open = (nodeType[id] == "o") ? "{" : "["
	close1 = (nodeType[id] == "o") ? "}" : "]"
	if (childCount[id] == 0) return open close1
	result = open "\n"
	for (i = 1; i <= childCount[id]; i++) {
		result = result spaces(indent + 2)
		if (nodeType[id] == "o") result = result childKey[id, i] ": "
		result = result serialize(childNode[id, i], indent + 2)
		if (i < childCount[id]) result = result ","
		result = result "\n"
	}
	return result spaces(indent) close1
}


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


function addOrganizationHooks(managedHooksId, orgHooksId,   i, j, eventName, orgEventId, eventId, group) {
	for (i = 1; i <= childCount[orgHooksId]; i++) {
		eventName = childKey[orgHooksId, i]
		gsub(/^"|"$/, "", eventName)
		orgEventId = childNode[orgHooksId, i]
		if (nodeType[orgEventId] != "a") fail("organization hooks: \"" eventName "\" must be an array")
		eventId = ensureChild(managedHooksId, eventName, "a")
		for (j = 1; j <= childCount[orgEventId]; j++) {
			group = childNode[orgEventId, j]
			if (orgMarker == "" || !index(serialize(group, 0), orgMarker)) {
				print "settings-merge: skipped organization hook in " eventName " (its command must use ${AGENTIC_ORGANIZATION_DIR})" > "/dev/stderr"
				continue
			}
			appendChild(eventId, "", group)
		}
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
	if (orgHooksFile != "") {
		orgHooksId = parseJson(readFile(orgHooksFile))
		if (nodeType[orgHooksId] != "o") fail("organization hooks.json must contain a JSON object")
		addOrganizationHooks(managedHooksId, orgHooksId)
	}

	rootId = parseJson(readFile(settingsFile))
	if (nodeType[rootId] != "o") fail("settings.json must contain a JSON object")

	permissionsId = ensureChild(rootId, "permissions", "o")
	setPrimitive(permissionsId, "disableBypassPermissionsMode", "\"disable\"")
	setPrimitive(permissionsId, "disableAutoMode", "\"disable\"")
	mergeRules(permissionsId, "ask")
	mergeRules(permissionsId, "deny")
	mergeHooks(rootId, managedHooksId)

	print serialize(rootId, 0)
}
