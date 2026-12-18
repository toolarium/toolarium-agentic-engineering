#########################################################################
#
# json.awk
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# JSON parser, node helpers and serializer, loaded together with another
# awk script (awk -f json.awk -f <script>.awk). Nodes are objects (o),
# arrays (a) or primitives (p); primitives keep their raw JSON text.
# Variable (-v): scriptName, the prefix of error messages.


#########################################################################
# error handling and file helpers
#########################################################################
function fail(message) {
	print scriptName ": " message > "/dev/stderr"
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
# EOF
#########################################################################
