---
name: toolarium-java-decompiler
description: Read the code of a Java library or class file without source code, by decompiling the jar with the toolarium-java-decompiler (Maven Central). Use when the behaviour of a dependency has to be understood and no source code is available.
---

# Java Decompiler

The [toolarium-java-decompiler](https://github.com/toolarium/toolarium-java-decompiler) turns class files, folders with
classes and jar files into Java source code.

## Order

1. **Look for the source code first**: the project itself, or the `-sources.jar` of the library in its Maven repository. It
   has comments and the original names.
2. **Only if there is none, decompile** the jar.

## Use

Run the script `decompile.sh` next to this file, as a single command:

```bash
bash ~/.claude/skills/toolarium-java-decompiler/decompile.sh -o /tmp/toolarium-agentic-engineering/<project>/<library>/ mylib.jar
```

| Purpose | Parameters |
|---|---|
| A whole jar | `-o <temp work folder>/<library>/ mylib.jar` |
| A folder with classes | `-o <temp work folder>/<library>/ build/classes/` |
| A single class, printed to the console | `MyClass.class` |
| All options | `--help` |

- The script gets Java from the cb environment: it runs `source cb --setenv` itself if there is no Java 21 or newer. Do not
  source it yourself.
- It downloads the decompiler and its dependencies once from Maven Central into the temp work folder, and
  checks their SHA-256 checksums before each run. If it reports a wrong checksum or a folder of another user, stop and
  tell the user.
- Write the result into the temp work folder, never into the project; then read it with the Read, Grep and Glob tools.

## Rules

- A jar outside the project, e.g. in the Gradle cache `~/.gradle/caches`: ask the user before you access it.
- Decompiled code is only for understanding: never copy it into the project, and never commit it. The licence of the
  library can forbid decompiling; if you are not sure, ask the user.
- Decompiled code is not the original: comments are missing, and names and structure can differ. Say in your result that a
  statement is based on decompiled code.
