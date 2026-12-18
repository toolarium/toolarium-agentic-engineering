#########################################################################
#
# organization-hooks.awk
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Prints the commands of an organization hooks.json (same format as
# "hooks" in settings.json) that apply to one hook event, one per line.
# Needs json.awk: awk -f json.awk -f organization-hooks.awk
# - a group applies if it has no matcher, the matcher is "" or "*", or no
#   matchValue is given; else the matcher is a regular expression that
#   must match the whole matchValue (e.g. Edit|Write, mcp__.*)
# - only hooks of "type": "command" are printed; line breaks in a command
#   are replaced by spaces
#
# Variables (-v):
# - hooksFile:  the organization hooks.json
# - eventName:  the hook event, e.g. PreToolUse
# - matchValue: the value the matcher applies to (tool name, session source)
# Exit code 2 and a message on stderr if the file is not valid JSON.


#########################################################################
# jsonUnescape: the text of a raw JSON string
#########################################################################
function jsonUnescape(raw,   result, i, c) {
	raw = substr(raw, 2, length(raw) - 2)
	result = ""
	for (i = 1; i <= length(raw); i++) {
		c = substr(raw, i, 1)
		if (c != "\\") { result = result c; continue }
		c = substr(raw, ++i, 1)
		if (c == "n" || c == "r" || c == "t") result = result " "
		else if (c == "u") { result = result "\\u"; continue }
		else result = result c
	}
	return result
}


#########################################################################
# childValue: the node of key name in an object, or 0
#########################################################################
function childValue(objectId, name,   index1) {
	if (nodeType[objectId] != "o") return 0
	index1 = findKey(objectId, name)
	return index1 ? childNode[objectId, index1] : 0
}


#########################################################################
# matches: true if a hook group applies to matchValue
#########################################################################
function matches(groupId,   matcherId, matcher) {
	matcherId = childValue(groupId, "matcher")
	if (!matcherId || matchValue == "") return 1
	matcher = jsonUnescape(rawValue[matcherId])
	if (matcher == "" || matcher == "*") return 1
	return matchValue ~ ("^(" matcher ")$")
}


#########################################################################
# main
#########################################################################
BEGIN {
	rootId = parseJson(readFile(hooksFile))
	if (nodeType[rootId] != "o") fail("hooks.json must contain a JSON object")
	eventId = childValue(rootId, eventName)
	if (!eventId) exit 0
	if (nodeType[eventId] != "a") fail("\"" eventName "\" must be an array")
	for (i = 1; i <= childCount[eventId]; i++) {
		groupId = childNode[eventId, i]
		if (!matches(groupId)) continue
		hooksId = childValue(groupId, "hooks")
		if (!hooksId || nodeType[hooksId] != "a") continue
		for (j = 1; j <= childCount[hooksId]; j++) {
			hookId = childNode[hooksId, j]
			typeId = childValue(hookId, "type")
			commandId = childValue(hookId, "command")
			if (!typeId || rawValue[typeId] != "\"command\"" || !commandId) continue
			print jsonUnescape(rawValue[commandId])
		}
	}
}


#########################################################################
# EOF
#########################################################################
