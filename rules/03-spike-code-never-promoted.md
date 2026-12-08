# Rule 3: spike code is never promoted

A spike (rule 2) is throwaway code that answers one question against the real thing. Its numbers
and patterns are lifted into the app; its code is not. App code is written fresh, with its tests,
against its DESIGN section.

## Why
Spike code is written to get an answer fast: no error handling, paths written in, no tests.
Promoted, it carries all of that into the product.

## What happened
No incident was recorded; the rule came with the spike method itself.

## How it is checked
No check: nothing tells copied spike code from fresh code.

## Feedback so far
Helped in 7 projects, hurt in 0, never applied in 27 (2026-12-08).
