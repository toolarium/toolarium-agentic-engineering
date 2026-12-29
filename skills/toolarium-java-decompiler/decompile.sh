#!/usr/bin/env bash

#########################################################################
#
# decompile.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Runs the toolarium-java-decompiler with the given parameters. Downloads it
# once from Maven Central with its dependencies into the temp work folder, and
# takes Java from the cb environment (source cb --setenv). The SHA-256 checksum
# of every jar is checked before each run.


version="0.9.0"
minJavaVersion=21
repository="https://repo1.maven.org/maven2"
workFolder="/tmp/toolarium-agentic-engineering"
folder="$workFolder/java-decompiler-$version"
# the published jar does not contain ASM and SLF4J; versions as in its .pom.
# Each line: SHA-256 checksum and path; a new version needs new checksums
artifacts="ff12d4c97ea5bc3be511af8e41d8deb9ee1043ebb0f00f08b6f8de2f5aa5c67b com/github/toolarium/toolarium-java-decompiler/$version/toolarium-java-decompiler-$version.jar
8cadd43ac5eb6d09de05faecca38b917a040bb9139c7edeb4cc81c740b713281 org/ow2/asm/asm/9.7.1/asm-9.7.1.jar
9929881f59eb6b840e86d54570c77b59ce721d104e6dfd7a40978991c2d3b41f org/ow2/asm/asm-tree/9.7.1/asm-tree-9.7.1.jar
85b29371884ba31bb76edf22323c2c24e172c3267a67152eba3d1ccc2e041ef2 org/ow2/asm/asm-analysis/9.7.1/asm-analysis-9.7.1.jar
f885be71b5c90556f5f1ad1c4f9276b29b96057c497d46666fe4ddbec3cb43c6 org/ow2/asm/asm-util/9.7.1/asm-util-9.7.1.jar
44508fd1576500688c790b190acdd16fec4f8c79a3e0b900afd70503cf055f55 org/slf4j/slf4j-api/2.0.18/slf4j-api-2.0.18.jar
afb439c61fa287c9e1925523b13baab03617e724406a389d48b61c2c3e46b700 ch/qos/logback/logback-classic/1.5.38/logback-classic-1.5.38.jar
a855a0fc97b1d06f4efb1c3bba5ebd0eb508d8b58e68e89e4bbc23a85135c883 ch/qos/logback/logback-core/1.5.38/logback-core-1.5.38.jar"


#########################################################################
# hasJava: true if java is available in the needed version
#########################################################################
hasJava() {
	javaVersion=$(java -version 2>&1 | sed -n 's/.*version "\([0-9]*\).*/\1/p' | head -n 1)
	[ -n "$javaVersion" ] && [ "$javaVersion" -ge "$minJavaVersion" ]
}


#########################################################################
# hasChecksum: true if the file $1 has the SHA-256 checksum $2
#########################################################################
hasChecksum() {
	if command -v sha256sum >/dev/null 2>&1; then fileChecksum=$(sha256sum < "$1")
	else fileChecksum=$(shasum -a 256 < "$1")
	fi
	[ "${fileChecksum%% *}" = "$2" ]
}


#########################################################################
# preparePrivateFolder: creates the folder $1; false if another user could
# change files in it. On Windows, the temp folder belongs to the user anyway
#########################################################################
preparePrivateFolder() {
	mkdir -p "$1" || return 1
	case "$OSTYPE" in msys*|cygwin*) return 0 ;; esac
	[ ! -L "$1" ] && [ -O "$1" ] && chmod go-w "$1"
}


#########################################################################
# main
#########################################################################
if ! hasJava; then
	command -v cb >/dev/null 2>&1 && source cb --setenv --silent >/dev/null 2>&1
	hash -r
	if ! hasJava; then
		echo "Java $minJavaVersion or newer is needed, also the cb environment (source cb --setenv) has none. Ask the user to install it with cb --install java." >&2
		exit 1
	fi
fi

if ! preparePrivateFolder "$workFolder" || ! preparePrivateFolder "$folder"; then
	echo "The folder $folder can't be used: it can't be created, or it belongs to another user. Tell the user." >&2
	exit 1
fi

javaFolder="$folder"
separator=":"
command -v cygpath >/dev/null 2>&1 && javaFolder=$(cygpath -m "$folder") && separator=";"
classPath=""
while IFS=' ' read -r checksum artifact; do
	file="$folder/${artifact##*/}"
	# only the jars listed above, never other files in the folder
	classPath="$classPath${classPath:+$separator}$javaFolder/${artifact##*/}"
	[ -f "$file" ] && hasChecksum "$file" "$checksum" && continue
	# own name for each run: several can download at the same time
	part="$file.$$.part"
	if ! curl -fsS -o "$part" "$repository/$artifact"; then
		rm -f "$part"
		echo "Could not download $repository/$artifact" >&2
		exit 1
	fi
	if ! hasChecksum "$part" "$checksum"; then
		rm -f "$part"
		echo "Wrong checksum of $repository/$artifact, it is not used. Tell the user." >&2
		exit 1
	fi
	# on Windows, mv fails if another run already uses the jar: fine if that one is right
	if ! mv -f "$part" "$file"; then
		rm -f "$part"
		hasChecksum "$file" "$checksum" || exit 1
	fi
done <<EOF
$artifacts
EOF

# without a configuration, every class is logged
echo '<configuration><appender name="E" class="ch.qos.logback.core.ConsoleAppender"><target>System.err</target><encoder><pattern>%level %msg%n</pattern></encoder></appender><root level="WARN"><appender-ref ref="E"/></root></configuration>' > "$folder/logback.xml"

java "-Dlogback.configurationFile=$javaFolder/logback.xml" -cp "$classPath" com.github.toolarium.java.decompiler.JavaDecompiler "$@"
exit $?


#########################################################################
# EOF
#########################################################################
