#!/usr/bin/env bash
version=$(curl -sX GET https://api.github.com/repos/7ritn/VaulTLS/releases/latest | jq -r '.tag_name' | sed 's/^v//g')
printf "%s" "${version}"
