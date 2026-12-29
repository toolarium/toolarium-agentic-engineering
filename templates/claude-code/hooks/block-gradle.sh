#!/usr/bin/env bash

#########################################################################
#
# block-gradle.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Claude Code PreToolUse hook (Bash|PowerShell|Monitor): denies shell commands
# that run gradlew or gradle and names the cb command to use instead: gradlew
# and gradle lack the setup that cb (toolarium common-build) provides.
# Commands that only name such a file (git add gradlew) are not denied.
# Text matching is a safety net: a script that runs gradlew is not recognized
# (scripts in the temp work folder are checked by check-temp-script.sh).
# A project that is not built with cb can switch the hook off with hooks=off in
# .toolarium-agentic-engineering, but only if the opt-out is recorded in the
# Overrides table of AGENTS.md or CLAUDE.md.
# Implements docs/practices/enforce-rules-in-the-harness.md.
# Reads the hook input JSON from stdin; requires no jq.


LC_ALL=C
export LC_ALL


#########################################################################
# runsGradle: true if the command in the hook input $1 runs gradlew or gradle
#########################################################################
runsGradle() {
	printf '%s' "$1" | awk '
	# value of a JSON string field, unescaped
	function jsonValue(key,    i, c, n, result) {
		if (!match(input, "\"" key "\"[ \t]*:[ \t]*\"")) return ""
		n = length(input)
		result = ""
		for (i = RSTART + RLENGTH; i <= n; i++) {
			c = substr(input, i, 1)
			if (c == "\"") break
			if (c == "\\") {
				c = substr(input, ++i, 1)
				if (c == "n" || c == "r") c = "\n"
				else if (c == "t") c = "\t"
				else if (c == "u") {
					c = tolower(substr(input, i + 1, 4))
					i += 4
					c = (c in unicode) ? unicode[c] : "?"
				}
			}
			result = result c
		}
		return result
	}

	# name of a program without folder, in lower case
	function programName(name) {
		gsub(/\\/, "/", name)
		sub(/^.*\//, "", name)
		name = tolower(name)
		sub(/\.(exe|bat|cmd)$/, "", name)
		return name
	}

	# option of a program that runs another one, with a value in the next word
	function takesValue(name, option) {
		if (name == "xargs") return option ~ /^-[0rtxp]*[dEIJLnPRsSa]$/
		if (name == "timeout") return option ~ /^-[sk]$/
		if (name == "nice") return option == "-n"
		if (name == "env") return option ~ /^-[uC]$/
		if (name == "sudo") return option ~ /^-[ugCDhpRrTtU]$/
		if (name == "npx") return option ~ /^(-p|--package|-w|--workspace)$/
		if (name == "exec") return option == "-a"
		if (name == "time") return option ~ /^-[fo]$/
		if (name == "stdbuf") return option ~ /^-[ioe]$/
		if (name ~ /^(powershell|pwsh)$/) return tolower(option) ~ /^-(ex[a-z]*|ep|version|w[a-z]*|inputformat|outputformat|configurationname)$/
		if (name ~ shells) return option ~ /^([-+][A-Za-z]*[oO]|--rcfile|--init-file)$/
		return 0
	}

	# isStart: a program is expected; runner: program that runs the next one
	function endWord(    name) {
		if (!hasWord) return
		# find -exec runs the program named after it, {} is the file found
		if (isFind && previous ~ /^-(exec|execdir|ok|okdir)$/) { isStart = 1; runner = ""; variable = "" }
		if (findsGradle && isStart) gsub(/\{\}/, "gradlew", word)
		name = programName(word)
		if (isFile) isFile = 0
		else if (runner == "npx" && word ~ /^--call=/) texts[++textCount] = substr(word, 8)
		else if (word ~ /GradleWrapperMain$/ || (previous == "-jar" && name == "gradle-wrapper.jar")) found = 1
		else if (runner == "start-process") { if (name ~ gradle) found = 1 }
		# find -name gradlew, also gradlew*
		else if (previous ~ /^-i?(name|path|wholename)$/ && name ~ /^\**gradlew?[*?]*$/) findsGradle = 1
		else if ((runner == "npx" && previous ~ /^(-c|--call)$/) || (runner ~ shells && tolower(previous) ~ /^(-[a-z]*c|-command|\/\/?[ck])$/ && !takesValue(runner, previous))) { texts[++textCount] = word; isStart = 0; runner = "" }
		else if (runner ~ /^(eval|iex|invoke-expression)$/) texts[++textCount] = word
		else if (isStart && variable != "" && word != "=") { isStart = 0; variable = "" }
		else if (isStart) {
			if (word ~ /^\$[A-Za-z_][A-Za-z0-9_:]*$/) variable = word
			else if (word == "=") variable = ""
			else if (sub(/^\$[A-Za-z_][A-Za-z0-9_:]*=/, "", word)) { if (programName(word) ~ gradle) found = 1; isStart = 0 }
			else if (word ~ /^[A-Za-z_][A-Za-z0-9_]*=/) ;
			else if (runner != "" && (word ~ /^[-+]/ || takesValue(runner, previous) || word ~ /^[0-9.]+[smhd]?$/ || (runner == "cmd" && word ~ /^\/+[A-Za-z]$/))) { if (runner == "command" && word ~ /^-[vV]$/) isStart = 0 }
			# npx gradle@8
			else if (name ~ gradle || (runner == "npx" && name ~ /^gradlew?@/)) found = 1
			else if (name ~ shells || name ~ runners) runner = name
			else { isStart = 0; runner = ""; if (name == "find") isFind = 1 }
		}
		previous = word
		word = ""
		hasWord = 0
	}

	function startCommand() { endWord(); isStart = 1; runner = ""; variable = ""; previous = ""; isFile = 0; isFind = 0; findsGradle = 0 }

	# end of the here document that starts after the line break at position i; its text
	# is only a command if a shell gets it. Without an end, i is returned.
	function skipDocument(text, i, isShell,    start, length1, line) {
		start = i
		while (i < length(text)) {
			length1 = index(substr(text, i + 1), "\n")
			if (length1 == 0) length1 = length(text) - i + 1
			line = substr(text, i + 1, length1 - 1)
			gsub(/^[ \t]+|[ \t]+$/, "", line)
			if (line == document) {
				if (isShell) texts[++textCount] = substr(text, start + 1, i - start)
				return i + length1 - 1
			}
			i += length1
		}
		return start
	}

	# splits a command into words; quoted text is only a command if a shell runs it
	function parse(text,    i, n, c, next1, quote, depth, starts, runnersOf, assigned, inner, level, documentShell) {
		document = ""
		n = length(text)
		quote = ""
		depth = 0
		startCommand()
		for (i = 1; i <= n; i++) {
			c = substr(text, i, 1)
			next1 = substr(text, i + 1, 1)
			if (quote != "") {
				if (c == quote) { quote = ""; continue }
				if (quote == "\"" && c == escape && next1 ~ /["$`\\]/) { word = word next1; i++; continue }
				if (quote == "\"" && c == "$" && next1 == "(") {
					# "$(command)"
					level = 0
					for (inner = i + 1; inner <= n; inner++) {
						c = substr(text, inner, 1)
						if (c == "(") level++
						else if (c == ")" && --level == 0) break
					}
					texts[++textCount] = substr(text, i + 2, inner - i - 2)
					word = word "$"
					i = inner
					continue
				}
				if (quote == "\"" && c == "`" && escape != "`" && index(substr(text, i + 1), "`") > 0) {
					inner = index(substr(text, i + 1), "`")
					texts[++textCount] = substr(text, i + 1, inner - 1)
					i += inner
					continue
				}
				word = word c
			}
			else if (c == "\"" || c == "\047") { quote = c; hasWord = 1 }
			else if (c == "\\" && next1 ~ /["\047 $`;|&()]/ && escape == "\\") { word = word next1; hasWord = 1; i++ }
			else if (c == "\\" && next1 == "\n") i++
			else if (c == "`" && escape == "`") { if (next1 != "\n") { word = word next1; hasWord = 1 } i++ }
			else if (c == " " || c == "\t") endWord()
			else if (c == "#" && !hasWord) { while (i < n && substr(text, i + 1, 1) != "\n") i++ }
			else if (c == "$" && next1 == "{" && index(substr(text, i), "}") > 0) {
				inner = index(substr(text, i), "}")
				word = word substr(text, i, inner)
				hasWord = 1
				i += inner - 1
			}
			else if (c == "$" && next1 == "(") continue
			else if (c == "(") {
				assigned[++depth] = (word ~ /^[A-Za-z_][A-Za-z0-9_]*=$/)
				endWord()
				starts[depth] = isStart
				runnersOf[depth] = runner
				# files=(a b) is a list, no command
				inner = (assigned[depth] && substr(text, i - 1, 1) != "$")
				startCommand()
				if (inner) isStart = 0
			}
			# pattern of case
			else if (c == ")" && depth == 0) { word = ""; hasWord = 0; startCommand() }
			else if (c == ")") {
				endWord()
				isStart = starts[depth]
				runner = runnersOf[depth]
				variable = ""
				# A=$(command)/folder is one word
				if (assigned[depth] && next1 !~ /[ \t\n;|&)]/) { word = "a="; hasWord = 1 }
				depth--
			}
			else if (c == "<" && escape == "\\" && match(substr(text, i), /^<<-?[ \t]*["\047\\]?[A-Za-z_][A-Za-z0-9_]*["\047]?/)) {
				endWord()
				document = substr(text, i, RLENGTH)
				i += RLENGTH - 1
				gsub(/^<<-?[ \t]*|["\047\\]/, "", document)
				documentShell = (runner ~ shells)
			}
			else if (c == "\n" && document != "") { startCommand(); i = skipDocument(text, i, documentShell); document = "" }
			else if (c == "{" && (escape == "`" || (!hasWord && next1 ~ /[ \t\n]/))) startCommand()
			else if (c == "}" && (escape == "`" || !hasWord)) startCommand()
			else if (c == ">" || c == "<") {
				if (word ~ /^[0-9]$/) { word = ""; hasWord = 0 }
				endWord()
				while (substr(text, i + 1, 1) ~ /[<>&]/) i++
				isFile = 1
			}
			else if (c == ";" || c == "\n" || c == "|" || c == "&" || c == "`") startCommand()
			else { word = word c; hasWord = 1 }
		}
		endWord()
	}

	{ input = input $0 " " }

	END {
		unicode["0026"] = "&"; unicode["0027"] = "\047"; unicode["003c"] = "<"; unicode["003e"] = ">"; unicode["0009"] = "\t"; unicode["000a"] = "\n"
		gradle = "^gradlew?$"
		shells = "^(bash|sh|zsh|dash|ksh|cmd|powershell|pwsh)$"
		runners = "^(xargs|env|time|sudo|command|builtin|nohup|exec|timeout|nice|eval|iex|invoke-expression|start-process|start|call|winpty|setsid|stdbuf|caffeinate|npx|source|[.]|if|then|else|elif|do|while|until|!)$"
		escape = (jsonValue("tool_name") == "PowerShell") ? "`" : "\\"
		texts[textCount = 1] = jsonValue("command")
		for (t = 1; t <= textCount && t <= 100 && !found; t++) parse(texts[t])
		exit found ? 0 : 1
	}
	'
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
# main
#########################################################################
# most commands don't name gradle: leave before anything else is started
hookInput=$(cat)
case "$hookInput" in *[Gg][Rr][Aa][Dd][Ll][Ee]*) ;; *) exit 0 ;; esac

runsGradle "$hookInput" || exit 0
optedOut && exit 0

printf '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": "Never run gradlew or gradle, use cb instead: cb (full build), cb test (tests), cb <task> (other tasks). Compile only: cb -x test -x javadoc -x htmlDependencyReport -x checkstyleMain -x checkstyleTest, with src/integration/java also -x integration -x checkstyleIntegration. If cb is not available, ask the user to set it up. Only the user releases."}}\n'
exit 0


#########################################################################
# EOF
#########################################################################
