# <consumer> -> <producer>: request

Kind: contract | one-shot. <contract: one project reads another's data or API; stays while the
dependency does. one-shot: a rule change or feature ask; the producer deletes this file in the
commit that rules its last line, and docs-check fails an answered one-shot still present.>
Status: filed YYYY-MM-DD from the <consumer> side (`<path to consumer repo>`, <T-nnn or
Q-n there>). Lives in the PRODUCER's repo as `<consumer>_request.md`. Verdicts stay in the
consumer's DESIGN; this file carries expectations only. The producer appends to
"Reciprocal notes"; the consumer edits everything above it.

## Why this exists
<What the consumer is about to lock (schema, API, import) and why mismatches must surface
now, while both sides are cheap to change.>

## How <consumer> will consume <producer>
<Entry point, access mode (read-only?), which paths/files/endpoints the consumer touches
and which it never touches.>

## Mapping (<consumer> side, for context)
<Producer entity or field -> consumer entity or column. Name the consumer columns this
contract pins; a rename on either side updates this file in the same commit.>

## Requests, prioritized
### 1. <request>
<What, why the consumer needs it, what breaks without it.>

## What <consumer> does NOT need
<Producer data the consumer will never read; dropping it is fine.>

## Reciprocal notes (<producer> side, append here)
(none yet)
