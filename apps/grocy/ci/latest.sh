#!/usr/bin/env bash
# Always track the latest upstream Grocy release.
# PHP/SQLite compatibility is handled (and guarded) in the Dockerfile.
version=$(curl -sX GET https://api.github.com/repos/grocy/grocy/releases/latest | jq -r '.tag_name' | sed 's/^v//g')
printf "%s" "${version}"
