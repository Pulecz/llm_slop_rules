#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# plain.sh - text from another repo as a terminal may show it (2.39.0, auditer's review).
# Usage: ... | sh tools/plain.sh
# A folder's name or a journal's text can hold the bytes that move the cursor, clear the screen or turn the reading
# order; each comes out as `?`. A tab and a line break stay. The characters are those of release/tests/unseen.txt.
LC_ALL=C exec awk '{
    gsub(/[\001-\010\013-\037\177]|\357\270[\200-\217]/, "?")
    gsub(/\302[\200-\237\255]|\315\217|\330\234|\341\205[\237\240]/, "?")
    gsub(/\341\236[\264\265]|\341\240[\213-\217]|\342\200[\213-\217\250-\256]/, "?")
    gsub(/\342\201[\240-\257]|\343\205\244|\357\273\277|\357\276\240|\357\277[\260-\273]/, "?")
    gsub(/\360\233\262[\240-\243]|\360\235\205[\263-\272]|\363\240[\200-\277][\200-\277]/, "?")
    print }'
