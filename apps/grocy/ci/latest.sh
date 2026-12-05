#!/usr/bin/env bash
# Grocy 4.6.0+ requires PHP 8.5, and 4.7.x has SQLite 3.54 compatibility issues.
# Using 4.4.2 as a stable version compatible with PHP 8.4 + SQLite 3.48.
# (4.5.0 has a broken yarn.lock with missing git refs)
printf "%s" "4.4.2"
