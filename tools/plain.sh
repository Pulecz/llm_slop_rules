#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# plain.sh - text from another repo as a terminal may show it (2.39.0, auditer's review).
# Usage: ... | sh tools/plain.sh
# A folder's name or a journal's text can hold the bytes that move the cursor, clear the screen or turn the reading
# order; each comes out as `?`. A tab and a line break stay. The list is the one of docs-check (2.42.0).
exec sh "$(dirname "$0")/../templates/check-standard.sh" --plain
