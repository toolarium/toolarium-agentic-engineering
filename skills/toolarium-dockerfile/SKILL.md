---
name: toolarium-dockerfile
description: Dockerfile conventions: additional packages via ADDITIONAL_PACKAGES, keeping custom CA certificates possible in base images, and how to verify it. Use when writing, changing or reviewing a Dockerfile or container image.
---

# Dockerfile Conventions

## Additional packages

Operating-system packages that the image needs on top of its base image are declared through the `ADDITIONAL_PACKAGES` build argument, fed by the `dockerAdditionalPackages` build property. They are installed with the package manager of the base image:

```dockerfile
ARG ADDITIONAL_PACKAGES="@@dockerAdditionalPackages@@"

# alpine based images
RUN if [ -n "${ADDITIONAL_PACKAGES}" ]; then apk --no-cache add ${ADDITIONAL_PACKAGES}; fi

# debian / ubuntu based images
RUN if [ -n "${ADDITIONAL_PACKAGES}" ]; then \
      set -e; \
      apt-get update; \
      apt-get install -y --no-install-recommends ${ADDITIONAL_PACKAGES}; \
      rm -rf /var/lib/apt/lists/*; \
    fi
```

Rules:

- The install step must run **before** any step that removes the package manager (`dockerRemovePackageInstallationBinaries`) or strips binaries (`dockerRemoveNonEssentialBinaries`) — otherwise the packages are installed and immediately deleted again.
- When binaries are stripped, keep what the packages provide, because a package name is not a command name (`netcat-openbsd` ships `nc`). Ask the package manager which commands a package owns — `dpkg-query -L <package>`, `apk info -L <package>` — and do **not** diff the binary directories around the install step, which misses two cases:
    - a package the base image **already contains** installs nothing new, so the diff stays empty while its commands are stripped anyway
    - the command a user calls can be an **update-alternatives symlink owned by no package** (`/usr/bin/nc` → `/etc/alternatives/nc` → `/usr/bin/nc.openbsd`), so additionally keep every symlink in the binary directories that resolves to one of the package commands

  On debian / ubuntu match the merged-usr path as well: `netcat-openbsd` owns `/bin/nc.openbsd`, not `/usr/bin/nc.openbsd`.

  ```dockerfile
  for package in ${ADDITIONAL_PACKAGES}; do dpkg-query -L "$package" 2>/dev/null || true; done \
      | sed -n 's|^/\(usr/\)\?\(local/\)\?s\?bin/\([^/]*\)$|\3|p' | sort -u > /tmp/package-commands
  ```
- Keep the package list **empty by default** and add only what the runtime really needs. Every package adds operating-system findings to the container image vulnerability scan.
- Do not use `apt-get` for anything else: no full base-image upgrade, no ad-hoc tooling in other build steps. Base-image findings are handled by pulling a refreshed base image on every build.
- Installing packages makes the image build depend on the distribution archive (`archive.ubuntu.com`, the alpine mirrors) being reachable from the build agent. If that is a problem for a given image, ship the tool as an artifact instead (see below).

Note: the **build host** has Ubuntu APT issues (missing Ubuntu 2024 signing key `871920D1991BC93C` and broken post-invoke hooks). This concerns the host's own apt, not the apt inside the container build, which uses the package sources of the base image.

## Custom CA certificates

Images are often used as **base images** by others who add their own internal CA certificates on top. Every image must keep that possible — also a project that maintains its own `Dockerfile` instead of using a template of its organization config (`gradle/template/**/Dockerfile.template`).

### Required in the final image

| Path | Provided by | Needed for |
|---|---|---|
| `/usr/local/share/ca-certificates/` | `ca-certificates` | the drop-in directory the overlay copies into |
| `/usr/sbin/update-ca-certificates` | `ca-certificates` | rebuilding the trust store and the `<subject-hash>.0` symlinks |
| `/usr/bin/c_rehash` | `ca-certificates` | used by `update-ca-certificates` |
| `/etc/ssl/certs/ca-certificates.crt` | `ca-certificates-bundle` | the CA bundle the overlay appends to |
| `keytool` | JDK/JRE base image | JVM truststore import (java images only) |

Install the package **explicitly**, in the same step that installs the other base packages:

```dockerfile
# alpine based images
RUN apk --no-cache -U upgrade \
    && apk --no-cache add tzdata ca-certificates \
    ...

# debian / ubuntu based images
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*
```

Rules:

- **Never rely on the package being pulled in transitively.** On alpine, `apk add curl` only installs `ca-certificates-bundle`, so the bundle file exists while `update-ca-certificates` and `/usr/local/share/ca-certificates/` do not — the customer overlay then fails with `update-ca-certificates: not found` (exit code 127) even though the image looks like it has a working trust store.
- `ca-certificates` is **not** an additional package: it does not belong into `dockerAdditionalPackages` / `ADDITIONAL_PACKAGES` (which stays empty by default) but into the mandatory base install step, unconditionally.
- When binaries are stripped (`dockerRemoveNonEssentialBinaries`), rescue `update-ca-certificates`, `c_rehash` and `openssl` across the wipe and restore them afterwards.
- When the package manager is removed (`dockerRemovePackageInstallationBinaries`), the certificates must already be installed — and note that `apk del apk-tools` also purges `ca-certificates-bundle`, `ssl_client`, `libssl3` and `libcrypto3`, which leaves the image **without any trust store at all**. Removing `/etc/ssl/certs` is never acceptable.
- When the filesystem is made read-only (`dockerMakeFilesystemReadonly`), exclude the paths the overlay writes to via `dockerReadonlyFilesystemExcludePath`: `/etc/ssl/certs /usr/local/share/ca-certificates $JAVA_HOME/lib/security`.

### The customer overlay patterns

Which pattern applies follows from the image itself: `keytool` present → *services*, otherwise *ui*. Because our images end with `USER`, the overlay switches to `root` and back.

```dockerfile
# services (image with keytool, e.g. quarkus)
COPY cacerts/* /usr/local/share/ca-certificates/
RUN update-ca-certificates \
 && for crtFile in /usr/local/share/ca-certificates/*; \
    do \
      keytool -importcert -cacerts -storepass changeit -file ${crtFile} -alias $(basename ${crtFile} .crt) -noprompt; \
    done
```

```dockerfile
# ui (image without keytool, e.g. alpine / nuxtjs)
SHELL ["/bin/ash", "-eo", "pipefail", "-c"]
COPY cacerts/* /usr/local/share/ca-certificates/
RUN cat /usr/local/share/ca-certificates/customer-internal*.crt >> /etc/ssl/certs/ca-certificates.crt \
&& update-ca-certificates
```

The *ui* pattern also exists in a variant that swaps in an internal apk mirror and runs `apk add --no-cache ca-certificates` itself. Do not treat that variant as a reason to leave `ca-certificates` out of the image: it repairs the image on the fly and only works as long as `apk` and `/etc/apk` are present.

### Verification

A change to an image's package or hardening steps must be verified against the overlay, not by reading the Dockerfile:

```bash
# 1. self-signed test CA (named customer-internal-*.crt so the ui glob matches)
openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 3650 \
    -subj "/CN=Customer Internal Root CA" -addext "basicConstraints=critical,CA:TRUE" \
    -keyout /dev/null -out cacerts/customer-internal-ca.crt
openssl x509 -hash -noout -in cacerts/customer-internal-ca.crt   # -> <subject-hash>

# 2. build the image, then the overlay (FROM <image>, USER root, pattern, USER <runtime user>)
# 3. verify in the running container
docker run --rm --entrypoint sh <overlay-image> -c '
    grep -q "$(sed -n 3p /usr/local/share/ca-certificates/customer-internal-ca.crt)" /etc/ssl/certs/ca-certificates.crt
    [ -e /etc/ssl/certs/<subject-hash>.0 ]'
```

The certificate counts as trusted when the PEM is part of `/etc/ssl/certs/ca-certificates.crt` **and** `update-ca-certificates` has created the `/etc/ssl/certs/<subject-hash>.0` symlink — for java images additionally `keytool -list -cacerts -storepass changeit -alias <alias>`. A reference implementation of the full test (both patterns, negative control, auto-detection) is `test/template/dockerfile/dockerfile-test.sh --cert` in `<org>-devtools-config`.

### Documentation

A project with its own `Dockerfile` documents the applicable overlay pattern in its `README.md`, so consumers do not have to derive it from the image.

## External artifacts

Do not download and extract external artifacts (distributions, tarballs) with tooling inside the image build when the build can provide them:

- Use Docker's `ADD <url>` to download external artifacts directly, or add an archive the build has already prepared — `ADD` extracts a local tarball itself, so no `tar` runs inside the image build
- Extract tarballs with `--no-same-owner --no-same-permissions` to avoid permission errors in the rootless build environment
