#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# plain.sh - text from another repo as a terminal may show it (2.39.0, auditer's review).
# Usage: ... | sh tools/plain.sh
# A folder's name or a journal's text can hold the bytes that move the cursor, clear the screen or turn the reading
# order; each comes out as `?`. A tab and a line break stay.
LC_ALL=C exec awk '{
    gsub(/\302[\200-\237]|\342\200[\213-\217\250-\256]|\342\201[\240-\257]|\357\273\277|[\001-\010\013-\037\177]/, "?")
    print }'
