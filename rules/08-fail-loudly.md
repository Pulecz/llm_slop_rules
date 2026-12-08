# Rule 8: fail loudly

Strict config, no silent fallbacks, no swallowed errors. A program that cannot do what it was asked
stops and says why, with the file, the line or the value; a default stands in only where the design
names it.

## Why
A silent fallback turns a broken measurement into numbers that look right, and every decision made
on them is wrong.

## What happened
- 2026-07-28: a game's balance tool lied three ways without one error; every number from it had
  been taken as design signal until the geometry was checked by hand.
- 2026-08-07: a tool's failure was destructive and silent instead of loud.

## How it is checked
No check: it is a property of the code, which the project's own tests cover.

## Feedback so far
Helped in 5 projects, hurt in 2, never applied in 0 (2026-12-08).
