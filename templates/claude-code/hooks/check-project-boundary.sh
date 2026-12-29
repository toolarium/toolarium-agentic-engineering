#!/usr/bin/env bash

#########################################################################
#
# check-project-boundary.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Claude Code hook for PreToolUse, PostToolUse and PostToolUseFailure
# (Read|Edit|Write|NotebookEdit|Grep|Glob|Bash|PowerShell|Monitor):
# - asks the user before a path outside the current project is accessed. The
#   project is the git repository the session was started in. If the session was
#   started outside of a repository (e.g. in a folder with many projects), there
#   is no current project.
# - asks once per session and project (git repository): a yes to Read, Grep or
#   Glob allows reading; a yes to a change or a shell command allows both. The
#   approval is saved when the approved tool call has run (PostToolUse), in
#   ~/.claude/toolarium-project-access/<session>; the agent has no access to it.
# - asks every time for paths that are in no git repository
# - denies chained shell commands, redirects to files (also with tee, Tee-Object
#   and Out-File), and shell commands that read, search or list files (Bash and
#   PowerShell, not Monitor)
# Free without asking: ~/.claude/skills and <temp>/toolarium-agentic-engineering;
# for the file tools also the memory of the current project, and for reading the
# saved tool results of the current session (both next to the transcript).
# Text matching is a safety net, not a security boundary: paths that a script or
# program uses internally, and symbolic links, are not recognized.
# The opt-out hooks=off does not apply: the hook protects the other projects.
# Reads the hook input JSON from stdin; requires no jq.


LC_ALL=C
export LC_ALL

startDir="${CLAUDE_PROJECT_DIR:-$PWD}"
startDir="${startDir//\\//}"
projectRoot=""
folder="$startDir"
while [ -n "$folder" ]; do
	[ -e "$folder/.git" ] && projectRoot="$folder" && break
	case "$folder" in */*) folder="${folder%/*}" ;; *) break ;; esac
done

case "$OSTYPE" in msys*|cygwin*) BOUNDARY_WINDOWS=1 ;; *) BOUNDARY_WINDOWS=0 ;; esac
BOUNDARY_ROOT="$projectRoot"
BOUNDARY_START="$startDir"
BOUNDARY_HOME="$HOME"
BOUNDARY_TEMP="${TMPDIR:-/tmp}"
BOUNDARY_CONFIG="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
BOUNDARY_CONFIG="${BOUNDARY_CONFIG//\\//}"
BOUNDARY_STATE="$BOUNDARY_CONFIG/toolarium-project-access"
export BOUNDARY_WINDOWS BOUNDARY_ROOT BOUNDARY_START BOUNDARY_HOME BOUNDARY_TEMP BOUNDARY_CONFIG BOUNDARY_STATE
if ! [ -d "$BOUNDARY_STATE" ]; then mkdir -p "$BOUNDARY_STATE" && chmod 700 "$BOUNDARY_STATE"; fi

awk '
# value of a JSON string field, unescaped; found is set if the field exists
function jsonValue(key,    i, c, n, result) {
	found = 0
	if (!match(input, "\"" key "\"[ \t]*:[ \t]*\"")) return ""
	found = 1
	i = RSTART + RLENGTH
	n = length(input)
	result = ""
	while (i <= n) {
		c = substr(input, i, 1)
		if (c == "\"") break
		if (c == "\\") {
			i++
			c = substr(input, i, 1)
			if (c == "n" || c == "r") c = "\n"
			else if (c == "t") c = "\t"
			else if (c == "u") {
				c = tolower(substr(input, i + 1, 4))
				i += 4
				c = (c in unicode) ? unicode[c] : "?"
			}
		}
		result = result c
		i++
	}
	return result
}

# absolute path in one notation: slashes, C:/, no . and .., lower case on Windows
function normalize(path,    parts, n, i, count, kept, prefix, result) {
	gsub(/\\/, "/", path)
	if (path ~ /^~(\/|$)/) path = ENVIRON["BOUNDARY_HOME"] substr(path, 2)
	if (windows && path ~ /^\/[A-Za-z](\/|$)/) path = substr(path, 2, 1) ":" substr(path, 3)
	# /tmp of Git Bash is the temp folder of the user
	if (windows && temp != "" && path ~ /^\/tmp(\/|$)/) path = temp substr(path, 5)
	if (path !~ /^(\/|[A-Za-z]:)/) path = cwd "/" path
	prefix = (path ~ /^\/\//) ? "//" : ((path ~ /^\//) ? "/" : "")
	n = split(path, parts, "/")
	count = 0
	for (i = 1; i <= n; i++) {
		if (parts[i] == "" || parts[i] == ".") continue
		if (parts[i] == "..") { if (count > (prefix == "" ? 1 : 0)) count--; continue }
		kept[++count] = parts[i]
	}
	result = prefix
	for (i = 1; i <= count; i++) result = result (i > 1 ? "/" : "") kept[i]
	return windows ? tolower(result) : result
}

function addRoot(path) { if (path != "") roots[++rootCount] = normalize(path) }

# memory folder of Claude Code for a repository: C:/my/app is C--my-app
function memoryOf(folder) {
	folder = normalize(folder)
	# a letter such as u umlaut has several bytes, but is one -
	gsub(/[\200-\277]/, "", folder)
	gsub(/[^A-Za-z0-9]/, "-", folder)
	return ENVIRON["BOUNDARY_CONFIG"] "/projects/" folder "/memory"
}

function isInside(path, folder) { return path == folder || index(path, folder "/") == 1 }

function isAllowed(path,    i) {
	path = normalize(path)
	for (i = 1; i <= rootCount; i++) if (isInside(path, roots[i])) return 1
	return 0
}

function decide(decision, reason) {
	gsub(/[\\"]/, "", reason)
	gsub(/[^ -~]/, "?", reason)
	printf "{\"hookSpecificOutput\": {\"hookEventName\": \"PreToolUse\", \"permissionDecision\": \"%s\", \"permissionDecisionReason\": \"%s\"}}\n", decision, reason
	exit 0
}

function canRead(file,    line, result) {
	result = (getline line < file) >= 0
	close(file)
	return result
}

# git repository a normalized path is in; empty if there is none. A repository
# that contains the home folder is no project, otherwise it would open all of it
function projectOf(path) {
	if (path ~ /^\/\//) return ""
	while (path ~ /\//) {
		if (isInside(home, path)) return ""
		if (canRead(path "/.git/HEAD") || canRead(path "/.git")) return path
		sub(/\/[^\/]*$/, "", path)
	}
	return ""
}

function checkPath(path,    root) {
	path = normalize(path)
	if (path ~ /^\/dev\/(null|stdin|stdout|stderr|tty)$/) return
	pathCount++
	if (isInside(path, state)) denyState()
	if (isAllowed(path)) return
	root = projectOf(path)
	if (root == "") { if (noProject == "") noProject = path; return }
	if (("write", root) in approved) return
	if (level == "read" && (("read", root) in approved)) return
	if (!(root in asked)) { asked[root] = 1; askedList = askedList (askedList == "" ? "" : ", ") root }
}

function denyState() { decide("deny", "The approvals of the user are not accessible for the agent.") }

function askIfOutside(    root, reason) {
	if (askedList == "" && noProject == "") return
	if (askedList != "") {
		reason = (level == "read") ? "Allow READING in project " askedList " for this session? The first change or shell command there asks once more." \
			: "Allow CHANGES and shell commands in project " askedList " for this session?"
		if (toolUseId != "") for (root in asked) print "pending\t" toolUseId "\t" level "\t" root >> stateFile
	}
	if (noProject != "") reason = reason (reason == "" ? "" : " Also: ") noProject " is in no project, access is asked every time."
	decide("ask", reason)
}

# the approved call has run: the user said yes to exactly this call
function saveApproval(    line, parts, count, i, lines) {
	if (toolUseId == "") return
	while ((getline line < stateFile) > 0) if (split(line, parts, "\t") == 4 && parts[1] == "pending" && parts[2] == toolUseId) lines[++count] = "approved\t" parts[3] "\t" parts[4]
	close(stateFile)
	for (i = 1; i <= count; i++) print lines[i] >> stateFile
}

function loadApprovals(    line, parts) {
	while ((getline line < stateFile) > 0) if (split(line, parts, "\t") == 3 && parts[1] == "approved") approved[parts[2], parts[3]] = 1
	close(stateFile)
}

# text that may be a path: it is one if it is in a project or if firstFolder exists
function checkIfExists(path, firstFolder) {
	path = normalize(path)
	if (isInside(path, state) || isAllowed(path) || projectOf(path) != "") { checkPath(path); return }
	possible[++possibleCount] = path
	gsub(/\047/, "\047\\\047\047", firstFolder)
	existsTest = existsTest "[ -e \047" firstFolder "\047 ] && echo " possibleCount "\n"
}

# runs the collected tests for existence in one shell
function checkPossiblePaths(    number) {
	if (possibleCount == 0) return
	while ((existsTest | getline number) > 0) checkPath(possible[number])
	close(existsTest)
}

# first folder of an absolute path: /x or C:/x
function firstFolderOf(path) {
	path = normalize(path)
	if (match(path, /^([A-Za-z]:)?\/[^\/]*/)) return substr(path, 1, RLENGTH)
	return path
}

# part of a path before the first folder or file with a wildcard
function fixedPart(path) {
	if (match(path, /[*?\[{]/)) {
		path = substr(path, 1, RSTART - 1)
		if (!sub(/\/[^\/]*$/, "/", path)) path = ""
	}
	return path
}

# relative path in a folder that is in no project
function checkRelativePath(path, folder, isProgram,    fixed, isOption) {
	if (path == "" || path ~ /^(\/|~|[A-Za-z]:|[$%])/ || path ~ /(^|\/)\.\.(\/|$)/) return
	isOption = 0
	if (path ~ /^-/) {
		# -Cfolder
		if (path !~ /^-[A-Za-z]./) return
		path = substr(path, 3)
		isOption = 1
	}
	if (isProgram && path !~ /\//) return
	fixed = fixedPart(path)
	sub(/^(\.\/+)+/, "", fixed)
	if (fixed == "" || fixed == ".") { if (!isOption) checkPath(folder); return }
	path = folder "/" fixed
	if (isOption) { if (projectOf(normalize(path)) != "") checkPath(path); return }
	sub(/\/.*$/, "", fixed)
	checkIfExists(path, folder "/" fixed)
}

# current folder is in no project: checks each word that can be a relative path
function checkRelativeWords(    w, i, n, word, parts, folder) {
	folder = normalize(cwd)
	for (w = 1; w <= wordCount; w++) {
		word = words[w]
		gsub(/\\/, "/", word)
		if (isCommand[w]) folder = normalize(cwd)
		if (word ~ /:\/\//) continue
		checkRelativePath(word, folder, isCommand[w])
		n = split(word, parts, /[ \t\n"\047;|&()<>=,]+/)
		if (n > 1) for (i = 1; i <= n; i++) checkRelativePath(parts[i], folder, 0)
		# further paths of git -C <folder> are relative to this folder
		if (w > 1 && commandOf[w] == "git" && words[w - 1] == "-C") folder = normalize(word ~ /^(\/|~|[A-Za-z]:)/ ? word : folder "/" word)
	}
}

# replaces the variables of known folders by their value: $HOME, ${HOME},
# $env:TEMP, ${env:TEMP}, %TEMP%
function expandVariables(word,    result, name, value) {
	result = ""
	while (match(word, /\$\{?([Ee][Nn][Vv]:)?[A-Za-z_][A-Za-z0-9_]*(\([A-Za-z0-9]+\))?\}?|%[A-Za-z_]+%/)) {
		name = tolower(substr(word, RSTART, RLENGTH))
		value = substr(word, RSTART, RLENGTH)
		gsub(/[${}%]|env:/, "", name)
		if (name == "home" || name == "userprofile") value = home
		else if (name == "temp" || name == "tmp" || name == "tmpdir") value = temp
		else if (name == "pwd") value = normalize(cwd)
		else if (name == "claude_config_dir") value = normalize(ENVIRON["BOUNDARY_CONFIG"])
		else if (name == "claude_project_dir") value = normalize(ENVIRON["BOUNDARY_START"])
		else if (name == "localappdata") value = home "/AppData/Local"
		else if (name == "appdata") value = home "/AppData/Roaming"
		else if (name ~ /^(programfiles|programdata|systemroot|windir|homepath|systemdrive)/) value = "//" name
		result = result substr(word, 1, RSTART - 1) value
		word = substr(word, RSTART + RLENGTH)
	}
	return result word
}

# checks the absolute paths and those with .. in a word of a shell command. command is
# the program that gets it, for a part of a text in quotes it is empty and outer is set
function checkWord(word, command, outer,    parts, n, i, isShell, start, rest) {
	gsub(/\\/, "/", word)
	# a{b,c}d is abd and acd, a{1..3} any text
	if (tool != "PowerShell" && word ~ /\{/ && word !~ /[ \t\n"\047]/) {
		gsub(/\{[^{},\/]*\.\.[^{},\/]*\}/, "*", word)
		if (match(word, /\{[^{}]*,[^{}]*\}/)) {
			if (++expansions > 200) { if (noProject == "") noProject = "a path with many braces"; return }
			start = substr(word, 1, RSTART - 1)
			rest = substr(word, RSTART + RLENGTH)
			n = split(substr(word, RSTART + 1, RLENGTH - 2), parts, ",")
			for (i = 1; i <= n; i++) checkWord(start parts[i] rest, command, outer)
			return
		}
	}
	word = expandVariables(word)
	# the command in "$(...)" is checked on its own; the text after it is no absolute path
	while (gsub(/\$\([^()]*\)/, "$_", word)) ;
	# $(command)/../folder: nobody knows where this is
	if (word ~ /\$_[^ \t\n]*\/\.\.(\/|$)/) { pathCount++; if (noProject == "") noProject = "a path with .. after a command"; return }
	if (word !~ /[ \t\n]/ && isInside(normalize(word), state)) denyState()
	isShell = (command outer) ~ shells || (command outer) ~ /^(eval|env|ssh)$/
	# curl -d @file, file:///folder, file:///C:/folder
	sub(/^@/, "", word)
	if (sub(/^[Ff][Ii][Ll][Ee]:\/\/(localhost)?/, "", word)) sub(/^\/+[A-Za-z]:/, substr(word, match(word, /[^\/]/), 2), word)
	if (word ~ /[*?\[]/) checkStateWildcard(word)
	# an option in Git Bash (cmd //c, taskkill //IM), no path
	if (word ~ /^\/\/([A-Za-z]|\/*)$/ || (windows && word ~ /^\/\/[A-Za-z]+$/)) return
	# "Option B: text"
	if (outer != "" && !isShell && word ~ /^[A-Za-z]:$/) return
	if (isShell && word ~ /[ \t\n]/) { checkParts(word, command outer); return }
	# "../my folder"
	if (word ~ /^\.\.\// && word ~ /[ \t]/ && word !~ /["\047;|&()<>=,\n]/) { checkPath(word); return }
	# docker -v /folder:/target
	if (word ~ /^\/.*:\//) {
		n = split(word, parts, ":")
		for (i = 1; i <= n; i++) if (parts[i] != "") checkWord(parts[i], "", command outer == "" ? "-" : command outer)
		return
	}
	if (word ~ /^(~(\/|$)|[A-Za-z]:(\/|$)|\/\/)/) { checkPath(word); return }
	if (word ~ /^\//) {
		if (windows && tool == "PowerShell") {
			# \folder is a path of the current drive, /s an option: only existing folders
			n = substr(normalize(cwd), 1, 2)
			if (word != "/" && n ~ /^[a-z]:$/) checkIfExists(n word, firstFolderOf(n word))
		}
		else if (word == "/" || word ~ /^\/[^\/ \t\n]*[*?\[][^ \t\n]*$/) { if (outer == "" || isShell) checkPath(word) }
		else if (windows && word ~ /^\/[A-Za-z]\//) checkPath(word)
		else checkIfExists(word, firstFolderOf(word))
		return
	}
	if (word ~ /[ \t\n"\047;|&()<>=,]/) { checkParts(word, command outer); return }
	# -C/folder, -xf/folder/file, -fC:/folder, -Path:/folder
	if (tool != "PowerShell" && match(word, /^-[A-Za-z]+[A-Za-z]:\//)) { checkPath(substr(word, RLENGTH - 2)); return }
	if (word ~ /^-[A-Za-z]+:?(\/|~\/|\.\.(\/|$)|[A-Za-z]:\/)/) sub(/^-[A-Za-z]+:?/, "", word)
	if (match(word, /[^A-Za-z0-9_][A-Za-z]:\//)) { checkPath(substr(word, RSTART + 1)); return }
	if (word ~ /^(\/|~\/|[A-Za-z]:\/)/ || word ~ /(^|\/)\.\.(\/|$)/) checkPath(word)
}

# text in quotes (bash -c "..."), --option=path, a,b
function checkParts(text, outer,    parts, n, i) {
	n = split(text, parts, /[ \t\n"\047;|&()<>=,]+/)
	for (i = 1; i <= n; i++) if (parts[i] != "") checkWord(parts[i], "", outer == "" ? "-" : outer)
}

# name of a program without folder and .exe
function programName(word) {
	gsub(/\\/, "/", word)
	sub(/^.*\//, "", word)
	word = tolower(word)
	sub(/\.exe$/, "", word)
	return word
}

# a path with wildcards that matches the folder of the approvals or a file in it
function checkStateWildcard(path,    parts, stateParts, n, i, pattern) {
	n = split(state, stateParts, "/")
	if (split(normalize(path), parts, "/") < n) return
	for (i = 1; i <= n; i++) {
		pattern = parts[i]
		gsub(/\[[^\]]*\]/, "?", pattern)
		gsub(/[^A-Za-z0-9_*?\/ -]/, "[&]", pattern)
		gsub(/\[\^\]|\[\\\]/, ".", pattern)
		gsub(/\?/, ".", pattern)
		gsub(/\*/, ".*", pattern)
		if (stateParts[i] !~ ("^" pattern "$")) return
	}
	denyState()
}

# a program starts at the last word
function startProgram(name) {
	currentCommand = name
	isCommand[wordCount] = 1
	# programs that run the program named after them
	needCommand = (name ~ /^(xargs|env|time|sudo|command|builtin|nohup|exec|timeout|nice|eval|if|then|else|elif|do|while|until|!)$/) ? 2 : 0
	# number of arguments that are no files, for filters after a pipe
	patternOpen = (name ~ /^([ef]?grep|rg|sed|g?awk)$/)
	operandLimit = patternOpen ? 1 : ((name ~ /^(cat|tac|nl|less|more|head|tail|cut|sort|uniq|tr|wc|od)$/) ? 0 : -1)
	operandCount = 0
	# after a pipe, a reader may filter the output of the previous command
	if (name ~ (segment == 1 ? reader : lister)) readerCommand = name
}

# after a pipe, a filter must not read or write files
function denyFile() { if (tool == "Bash" && segment > 1) readerCommand = currentCommand }

# argument of a filter: marks its pattern and separators, denies files
function checkOperand(word, previous) {
	if (currentCommand ~ writer) { if (!isInput && isWrittenFile(word, previous)) redirected = 1; return }
	if (operandLimit < 0 || isInput == 2) return
	if (isInput) { if (word !~ /^\/dev\//) denyFile(); return }
	if (currentCommand ~ /^[ef]?grep$/ && word ~ /^(-[abcEFGHhIiLlnoPqsTUVvwxyZz0-9]*[rR]|--(dereference-)?recursive$)/) { readerCommand = currentCommand; return }
	# separators and characters, no paths: cut -d /, sort -t/, tr / _
	if (currentCommand == "tr" \
		|| (currentCommand == "cut" && (word ~ /^(-[nsz]*d.|--(output-)?delimiter=)/ || previous ~ /^(-[nsz]*d|--(output-)?delimiter)$/)) \
		|| (currentCommand == "sort" && (word ~ /^(-[bcdfghimnrsuzCMRV]*t.|--field-separator=)/ || previous ~ /^(-[bcdfghimnrsuzCMRV]*t|--field-separator)$/)) \
		|| (currentCommand ~ /^g?awk$/ && (word ~ /^(-F.|--field-separator=)/ || previous ~ /^(-F|--field-separator)$/))) { isSeparator[wordCount] = 1; return }
	# options with a file: sort -oa.txt, sort --output=a.txt, wc --files0-from=list
	if ((currentCommand == "sort" && word ~ /^(-[bcdfghimnrsuzCMRV]*o|--o|--fil)/) || (currentCommand == "wc" && word ~ /^--f/)) { denyFile(); return }
	if (word ~ /^-./) {
		if (patternOpen && givesPattern(currentCommand, word)) { operandLimit = 0; patternOpen = 0 }
		return
	}
	# grep -e pattern, grep -ve pattern
	if (previous ~ /^(-[A-Za-z]*e|--(regexp|expression|source))$/ && givesPattern(currentCommand, previous)) { isPattern[wordCount] = 1; return }
	if (filterTakesValue(currentCommand, previous)) return
	if (patternOpen) { patternOpen = 0; isPattern[wordCount] = 1 }
	else if (word ~ /^([0-9]+|-|\$null|\/dev\/.*)$/) return
	operandCount++
	if (operandCount > operandLimit) denyFile()
}

# argument of tee, Tee-Object or Out-File that is a file: the same as a redirect
function isWrittenFile(word, previous) {
	if (tool == "PowerShell" && tolower(word) ~ /^-(fi[a-z]*|l[a-z]*|pspath|path):./) return 1
	if (word ~ /^-./ || word ~ /^(\/dev\/(null|stdout|stderr|tty)|\$null)$/) return 0
	return !isWriterValue(previous)
}

# parameter of Tee-Object or Out-File with a value that is no file, e.g. -Variable name
function isWriterValue(option) {
	return tool == "PowerShell" && tolower(option) ~ /^-(va[a-z]*|in[a-z]*|e|en[a-z]*|w|wi[a-z]*|(error|warning|information|progress)action|ea|wa|infa|proga|(error|warning|information|out|pipeline)variable|ev|wv|iv|ov|pv|outbuffer|ob)$/
}

# option that contains the pattern or the script of a filter, or is followed by it
function givesPattern(name, option) {
	if (name ~ /^[ef]?grep$/) return option ~ /^(-[abcEFGHhIiLlnoPqsTUVvwxyZz0-9]*[ef]|--(regexp|file)(=|$))/
	if (name == "rg") return option ~ /^(-[A-Za-z]*[ef]$|--(regexp|file)(=|$))/
	if (name == "sed") return option ~ /^(-[nrEsuz]*[ef]|--(expression|file)(=|$))/
	if (name ~ /^g?awk$/) return option ~ /^(-[ef]|--(source|file)(=|$))/
	return 0
}

# option of a filter with a value in the next word, also after combined options: sort -nk 2,2
function filterTakesValue(name, option) {
	if (option !~ /^-/) return 0
	if (name == "cut") return option ~ /^(-[nsz]*[bcf]|--(bytes|characters|fields))$/
	if (name == "sort") return option ~ /^(-[bcdfghimnrsuzCMRV]*[kST]|--(key|buffer-size|temporary-directory|parallel|batch-size|sort))$/
	if (name == "od") return option ~ /^(-[abcdfhilosvxBDFHILOX]*[AjNSt]|--(address-radix|skip-bytes|read-bytes|format))$/
	if (name ~ /^(head|tail)$/) return option ~ /^(-[qvzfF]*[ncs]|--(lines|bytes|sleep-interval|pid))$/
	if (name == "nl") return option ~ /^(-p?[bdfhilnsvw]|--(body-numbering|number-format|number-separator|number-width))$/
	if (name == "tac") return option ~ /^(-[br]*s|--separator)$/
	if (name ~ /^[ef]?grep$/) return option ~ /^(-[abcEFGHhIiLlnoPqsTUVvwxyZz]*[fmABCdD]|--(file|max-count|after-context|before-context|context|label))$/
	if (name == "rg") return option ~ /^(-[A-Za-z]*[fmABCgtTrjMdE]|--(file|max-count|after-context|before-context|context|glob|type|type-not|replace|threads|max-columns|max-depth|encoding|color|colors|sort))$/
	if (name == "sed") return option ~ /^(-[nrEsuz]*[fl]|--(file|line-length))$/
	if (name ~ /^g?awk$/) return option ~ /^(-[vf]|--(assign|file))$/
	return 0
}

# option of a program that runs another one, with a value in the next word
function takesValue(name, option) {
	if (name == "xargs") return option ~ /^(-[0rtxp]*[dEIJLnPRsSa]|--(delimiter|max-args|max-procs|max-chars|arg-file|process-slot-var))$/
	if (name == "timeout") return option ~ /^(-[sk]|--(signal|kill-after))$/
	if (name == "nice") return option ~ /^(-n|--adjustment)$/
	if (name == "env") return option ~ /^(-[uC]|--(unset|chdir))$/
	if (name == "sudo") return option ~ /^(-[ugCDhpRrTtU]|--(user|group|chdir|host|prompt))$/
	if (name == "exec") return option == "-a"
	if (name == "time") return option ~ /^-[fo]$/
	return 0
}

function endWord(    previous, isFile) {
	if (hasWord) {
		previous = words[previousIndex > 0 ? previousIndex : wordCount]
		previousIndex = 0
		words[++wordCount] = word
		# 1: file after <, 2: target after >
		isInput = nextIsInput
		nextIsInput = 0
		# < file command
		isFile = (isInput && needCommand > 0)
		# bash -c "command", pwsh -Command command
		if (needCommand == 0 && currentCommand ~ shells && tolower(previous) ~ /^(-[a-z]*c|-command|\/\/?[ck])$/) {
			if (currentCommand == "cmd" && tolower(word) ~ /^type([ \t]|$)/) readerCommand = "type"
			if (word ~ /[ \t\n]/) nested[++nestedCount] = word
			else needCommand = 1
		}
		if (isFile) { }
		else if (needCommand == 1) {
			if (word !~ /^[A-Za-z_][A-Za-z0-9_]*=/ && word !~ /^\$[A-Za-z_][A-Za-z0-9_:]*$/ && word !~ /^[-+]?=$/ \
				&& !(tool == "PowerShell" && (word ~ /^(\[[^ \t]*\])?\$[A-Za-z_][A-Za-z0-9_:.]*[-+]?$/ || tolower(word) == "in"))) {
				viaXargs = 0
				startProgram(programName(word))
			}
		} else if (needCommand == 2) {
			if (currentCommand == "command" && word ~ /^-[vV]$/) needCommand = 0
			else if (!takesValue(currentCommand, previous) && word !~ /^-/ && word !~ /^[0-9.]+[smhd]?$/ && word !~ /^[A-Za-z_][A-Za-z0-9_]*=/) {
				if (currentCommand == "eval" && word ~ /[ \t\n]/) { nested[++nestedCount] = word; needCommand = 0 }
				else {
					# also xargs timeout 5 grep
					if (currentCommand == "xargs") viaXargs = 1
					if (viaXargs && programName(word) ~ reader) readerCommand = programName(word)
					if (viaXargs && programName(word) ~ writer) redirected = 1
					startProgram(programName(word))
				}
			}
		} else checkOperand(word, previous)
		commandOf[wordCount] = isFile ? "" : currentCommand
	}
	word = ""
	hasWord = 0
}

# "$(" in a word: the command around it goes on after ")"
function saveCommand() {
	sub(/\$$/, "", word)
	savedWord[parens] = word
	savedIndex[parens] = wordCount
	savedInput[parens] = nextIsInput
	savedCommand[parens] = currentCommand
	savedNeed[parens] = needCommand
	savedLimit[parens] = operandLimit
	savedCount[parens] = operandCount
	savedOpen[parens] = patternOpen
	savedSegment[parens] = segment
	word = ""
	hasWord = 0
}

function restoreCommand() {
	word = savedWord[parens] "$_"
	hasWord = 1
	previousIndex = savedIndex[parens]
	nextIsInput = savedInput[parens]
	currentCommand = savedCommand[parens]
	needCommand = savedNeed[parens]
	operandLimit = savedLimit[parens]
	operandCount = savedCount[parens]
	patternOpen = savedOpen[parens]
	segment = savedSegment[parens]
}

# command in "$(...)" or "`...`" at the start of text
function nestedCommand(text,    i, c, depth) {
	if (substr(text, 1, 1) == "`") {
		text = substr(text, 2)
		return index(text, "`") > 0 ? substr(text, 1, index(text, "`") - 1) : text
	}
	depth = 0
	for (i = 2; i <= length(text); i++) {
		c = substr(text, i, 1)
		if (c == "(") depth++
		else if (c == ")" && --depth == 0) break
	}
	return substr(text, 3, i - 3)
}

# a new command starts: $(...), (...), {...}
function startCommand() {
	endWord()
	nextIsInput = 0
	segment = 1
	needCommand = 1
}

# splits a shell command into words; sets chained, redirected and readerCommand
function parseCommand(text,    i, n, c, next1, quote, escape, depth, tables, target) {
	escape = (tool == "PowerShell") ? "`" : "\\"
	sub(/^[ \t\n]+/, "", text)
	sub(/[ \t\n]+$/, "", text)
	n = length(text)
	quote = ""
	segment = 1
	needCommand = 1
	nextIsInput = 0
	previousIndex = 0
	parens = 0
	depth = 0
	tables = 0
	for (i = 1; i <= n; i++) {
		c = substr(text, i, 1)
		next1 = substr(text, i + 1, 1)
		if (quote != "") {
			if (c == quote) quote = ""
			else if (c == escape && quote == "\"" && (tool == "PowerShell" || next1 ~ /["\\$`]/)) { word = word next1; i++ }
			else {
				word = word c
				# "$(cat file)"
				if (quote == "\"" && ((c == "$" && next1 == "(") || c == "`")) {
					target = nestedCommand(substr(text, i))
					nested[++nestedCount] = target
					target = substr(text, i + 1, length(target) + (c == "$" ? 2 : 1))
					word = word target
					i += length(target)
				}
			}
		} else if (c == escape) {
			i++
			if (next1 != "\n") { word = word next1; hasWord = 1 }
		} else if (c == "\"" || c == "\047") { quote = c; hasWord = 1 }
		else if (c == "$" && next1 == "{" && index(substr(text, i), "}") > 0) {
			# ${name} is one word
			target = substr(text, i, index(substr(text, i), "}"))
			word = word target
			hasWord = 1
			i += length(target) - 1
		}
		else if (c == " " || c == "\t") endWord()
		# in Bash, only a single { starts a block: {} and a{b,c} are text
		else if (c == "{" && (tool == "PowerShell" || (!hasWord && next1 ~ /[ \t\n]/))) {
			depth++
			isTable[depth] = (substr(text, i - 1, 1) == "@")
			tables += isTable[depth]
			if (isTable[depth]) endWord()
			else startCommand()
		}
		else if (c == "}" && (tool == "PowerShell" || !hasWord)) { if (depth > 0) { tables -= isTable[depth]; depth-- } endWord() }
		else if (c == ";" || c == "\n") { endWord(); if (tables == 0) chained = 1 }
		else if (c == "|") {
			endWord()
			segment++
			needCommand = 1
			if (next1 == "|") { chained = 1; i++ }
			else {
				# |& and a line break after the pipe belong to the pipe
				if (next1 == "&") i++
				while (substr(text, i + 1, 1) ~ /[ \t\n]/) i++
			}
		}
		else if (c == "&") {
			endWord()
			if (next1 == "&") { chained = 1; i++ }
			# PowerShell: & before a program is the call operator
			else if (next1 != ">" && !(tool == "PowerShell" && needCommand == 1)) chained = 1
		} else if (c == ">") {
			# 2>file
			if (word ~ /^([0-9]+|\*)$/) { word = ""; hasWord = 0 }
			endWord()
			nextIsInput = 2
			target = substr(text, i + 1)
			sub(/^>/, "", target)
			if (target ~ /^&[0-9-]/) i++
			else if (target !~ /^[ \t]*(\/dev\/null|\$null)([ \t\n;|&)]|$)/) redirected = 1
		} else if (c == "(") {
			isSubstitution[++parens] = (word ~ /\$$/)
			# Out-File (Join-Path . out.txt): the command goes on after ")"
			if (!isSubstitution[parens]) {
				endWord()
				isSubstitution[parens] = (tool == "PowerShell" && needCommand == 0 && currentCommand ~ writer)
			}
			if (isSubstitution[parens]) saveCommand()
			startCommand()
		} else if (c == "`") startCommand()
		else if (c == ")") {
			endWord()
			# $(command)/folder is one word, /folder is no absolute path
			if (parens > 0 && isSubstitution[parens]) restoreCommand()
			else {
				operandLimit = -1
				if (next1 ~ /[\/A-Za-z0-9._-]/) { word = "$_"; hasWord = 1 }
			}
			if (parens > 0) parens--
		}
		# PowerShell: $x=command
		else if (c == "=" && tool == "PowerShell" && needCommand == 1 && word ~ /^(\[[^ \t]*\])?\$[A-Za-z_][A-Za-z0-9_:.]*[-+]?$/) endWord()
		else if (c == "<") { endWord(); nextIsInput = 1 }
		else { word = word c; hasWord = 1 }
	}
	endWord()
}

{ input = input $0 " " }

END {
	unicode["0026"] = "&"; unicode["0027"] = "\047"; unicode["003c"] = "<"; unicode["003e"] = ">"; unicode["0009"] = "\t"; unicode["000a"] = "\n"
	windows = ENVIRON["BOUNDARY_WINDOWS"] + 0
	tool = jsonValue("tool_name")
	cwd = ENVIRON["BOUNDARY_START"]
	value = jsonValue("cwd")
	if (found && value != "") cwd = value
	gsub(/\\/, "/", cwd)

	# as C:/..., because a leading / is no path for PowerShell on Windows
	home = normalize(ENVIRON["BOUNDARY_HOME"])
	temp = windows ? normalize(home "/AppData/Local/Temp") : normalize(ENVIRON["BOUNDARY_TEMP"])
	state = normalize(ENVIRON["BOUNDARY_STATE"])
	toolUseId = jsonValue("tool_use_id")
	gsub(/[^A-Za-z0-9_-]/, "_", toolUseId)
	value = jsonValue("session_id")
	gsub(/[^A-Za-z0-9_-]/, "_", value)
	stateFile = ENVIRON["BOUNDARY_STATE"] "/" (value == "" ? "unknown" : value)
	value = jsonValue("hook_event_name")
	if (value ~ /^PostToolUse/) { saveApproval(); exit 0 }
	loadApprovals()
	level = (tool == "Read" || tool == "Grep" || tool == "Glob") ? "read" : "write"

	value = ENVIRON["BOUNDARY_ROOT"]
	if (value != "" && !isInside(home, normalize(value))) addRoot(value)
	addRoot(ENVIRON["BOUNDARY_HOME"] "/.claude/skills")
	addRoot(ENVIRON["BOUNDARY_CONFIG"] "/skills")
	addRoot("/tmp/toolarium-agentic-engineering")
	# /tmp on macOS
	addRoot("/private/tmp/toolarium-agentic-engineering")
	addRoot(ENVIRON["BOUNDARY_TEMP"] "/toolarium-agentic-engineering")
	addRoot(temp "/toolarium-agentic-engineering")
	# files of Claude Code itself: <config>/projects/<project>/<session>.jsonl
	value = jsonValue("transcript_path")
	gsub(/\\/, "/", value)
	if (tool !~ /^(Bash|PowerShell|Monitor)$/ && sub(/\.jsonl$/, "", value) && isInside(normalize(value), normalize(ENVIRON["BOUNDARY_CONFIG"] "/projects"))) {
		if (level == "read") addRoot(value "/tool-results")
		sub(/\/[^\/]*$/, "", value)
		addRoot(value "/memory")
		# started in a subfolder or a worktree: the memory belongs to the main repository
		value = ENVIRON["BOUNDARY_ROOT"]
		if (value != "") {
			addRoot(memoryOf(value))
			if ((getline line < (value "/.git")) > 0 && sub(/^gitdir:[ \t]*/, "", line)) {
				gsub(/\\/, "/", line)
				if (line !~ /^(\/|[A-Za-z]:)/) line = value "/" line
				if (sub(/\/\.git\/worktrees\/[^\/]*$/, "", line)) addRoot(memoryOf(line))
			}
		}
	}
	writer = "^(tee|tee-object|out-file)$"
	shells ="^(bash|sh|zsh|dash|ksh|cmd|powershell|pwsh)$"
	lister = "^(find|ls|dir|gc|gci|get-content|get-childitem)$"
	reader = "^(cat|tac|nl|less|more|head|tail|cut|sort|uniq|tr|wc|od|sed|awk|gawk|grep|egrep|fgrep|rg|find|findstr|ls|dir|gc|gci|sls|get-content|get-childitem|select-string" (tool == "PowerShell" ? "|type" : "") ")$"

	if (tool == "Bash" || tool == "PowerShell" || tool == "Monitor") {
		command = jsonValue("command")
		if (tolower(command) ~ /toolarium-project-access/) denyState()
		parseCommand(command)
		for (i = 1; i <= nestedCount; i++) parseCommand(nested[i])
		for (w = 1; w <= wordCount; w++) if (programName(words[w]) == "check-project-boundary.sh" && (isCommand[w] || commandOf[w] ~ shells)) decide("deny", "This hook is only started by Claude Code, otherwise approvals could be forged.")
		if (tool != "Monitor") {
			if (chained) decide("deny", "Chained command. Rule: run each shell command on its own, without ; && || & or several lines.")
			if (redirected) decide("deny", "Redirect to a file. Rule: no redirects to files; use the Write tool.")
			if (readerCommand != "") decide("deny", "Command " readerCommand " reads, searches or lists files. Rule: use the Read, Grep and Glob tools.")
		}
		isApi = 0
		for (w = 1; w <= wordCount; w++) {
			if (isCommand[w]) isApi = 0
			if (commandOf[w] == "gh" && words[w] == "api" && isCommand[w - 1]) isApi = 1
			# no paths: awk -F /, the pattern of a filter (/error/), a request path of gh api
			if (isSeparator[w]) continue
			if (isPattern[w] && (commandOf[w] ~ /grep$|^rg$/ || words[w] ~ /^\/([^\/\\]|\\.)*\/[A-Za-z]*([ \t]*\{.*\})?$/)) continue
			if (isApi && words[w] ~ /^\/[A-Za-z]/ && words[w - 1] != "--input") continue
			checkWord(words[w], commandOf[w], "")
		}
		# relative paths belong to the current folder. If that is in no project (e.g. a folder with
		# many projects), the command has to name what it accesses, otherwise it is asked
		if (isAllowed(cwd) || projectOf(normalize(cwd)) != "") { checkPath(cwd); checkPossiblePaths() }
		else {
			checkRelativeWords()
			checkPossiblePaths()
			if (pathCount == 0) checkPath(cwd)
		}
	} else if (tool == "Grep" || tool == "Glob") {
		base = jsonValue("path")
		if (base == "") base = cwd
		else checkPath(base)
		value = (tool == "Glob") ? jsonValue("pattern") : ""
		gsub(/\\/, "/", value)
		if (value !~ /^(\/|~|[A-Za-z]:)/) value = base "/" value
		# the folder before the first wildcard; .. after a wildcard can leave it
		checkPath(fixedPart(value))
		if (value ~ /(^|\/)\.\.(\/|$)/) checkPath(value)
	} else {
		value = jsonValue("file_path")
		if (!found) value = jsonValue("notebook_path")
		if (found && value != "") checkPath(value)
	}
	askIfOutside()
}
'
exit $?


#########################################################################
# EOF
#########################################################################
