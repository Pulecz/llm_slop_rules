# Rule 20: dependencies and secrets go through DESIGN

A new dependency, network call, credential or file outside the repo needs its `D-nnn` row in `DESIGN.md`
before the code that uses it.

## Why
Each one is a cost or a risk the human carries after the session ends: a supply chain, a service
that can go away, a secret that can leak, a file the repo does not own.

## What happened
No incident was recorded; the rule was written ahead of one.

## How it is checked
No check; auditer's fast pass (rule 17), where it is set up, flags a new dependency at commit.

## Feedback so far
Helped in 6 projects, hurt in 2, never applied in 10 (2026-12-08).
