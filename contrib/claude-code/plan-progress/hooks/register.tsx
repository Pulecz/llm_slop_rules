// SPDX-License-Identifier: GPL-3.0-or-later
// plan-progress: a band above the prompt showing how far the session's plan is.
// Convention (llm_slop_rules rule 18): a plan with more than a few commits carries
// its steps as `- [ ] step` lines in the plan file; the session ticks `- [x]` as steps are done.
// The plan file is learned from the plan-mode exit notice and remembered per project root in
// the plugin store, bound to the session id, so a resumed or compacted session finds it again
// and a new session in the same directory does not inherit the previous one (0.4.0; 0.3.x
// keyed by root alone and showed the old plan after /clear). No guessing from the newest file
// in ~/.claude/plans (0.3.0). After a `git commit` whose plan count has not moved since the
// previous commit, one context line reminds the model to tick (0.4.0; archive_tool ran a
// plan to 2 commits and 43 tool calls at 0/5). Each tick closes a step: its work and the
// owner's wait (the time between a turn's end and the next prompt, and inside question and
// plan-approval dialogs) come from the mod's own clock; one line tells the model its ratio,
// one record goes to the plugin store (0.6.0, rule 26; llm_slop_rules
// RESEARCH_plan_timing.md 6a). 0.7.0: an estimate is read from the whole item (wrapped lines,
// sub-bullets) with a note allowed after the minutes; the plan-approval notice restarts the
// step's clock; until the first tick the system-prompt line adds the plan's estimates against
// the fleet median; a repo whose CLAUDE.md stamp is older than the standard's VERSION gets a
// line saying the current rules apply. ASCII source: glyphs are escapes.
import { atom, read, update } from 'claude-code'
import type { EngineInterface as Engine, Register, SessionUsage, ToolCallResult } from 'claude-code'

import type { Progress, Said } from '../types'

const planPath = atom({ plugin: 'plan-progress', key: 'planPath' } as const, null)
const progress = atom({ plugin: 'plan-progress', key: 'progress' } as const, null)
const isHidden = atom({ plugin: 'plan-progress', key: 'isHidden' } as const, false)
const checkpointAt = atom({ plugin: 'plan-progress', key: 'checkpointAt' } as const, null)
const planSession = atom({ plugin: 'plan-progress', key: 'planSession' } as const, null)
const doneAtLastCommit = atom({ plugin: 'plan-progress', key: 'doneAtLastCommit' } as const, null)
const nowSince = atom({ plugin: 'plan-progress', key: 'nowSince' } as const, null)
const waitMs = atom({ plugin: 'plan-progress', key: 'waitMs' } as const, 0)
const hostMs = atom({ plugin: 'plan-progress', key: 'hostMs' } as const, 0)
const idleFrom = atom({ plugin: 'plan-progress', key: 'idleFrom' } as const, null)
const openSteps = atom({ plugin: 'plan-progress', key: 'openSteps' } as const, null)
const planEst = atom({ plugin: 'plan-progress', key: 'planEst' } as const, 0)
const planWork = atom({ plugin: 'plan-progress', key: 'planWork' } as const, 0)
const behind = atom({ plugin: 'plan-progress', key: 'behind' } as const, null)
const uncapped = atom({ plugin: 'plan-progress', key: 'uncapped' } as const, false)
const median = atom({ plugin: 'plan-progress', key: 'median' } as const, null)
const callsSinceTick = atom({ plugin: 'plan-progress', key: 'callsSinceTick' } as const, null)
const said = atom({ plugin: 'plan-progress', key: 'said' } as const, null)
const seen = atom({ plugin: 'plan-progress', key: 'seen' } as const, null)
const isForeign = atom({ plugin: 'plan-progress', key: 'isForeign' } as const, false)
const pages = atom({ plugin: 'plan-progress', key: 'pages' } as const, null)
const touching = atom({ plugin: 'plan-progress', key: 'touching' } as const, 0)
const hasFailed = atom({ plugin: 'plan-progress', key: 'hasFailed' } as const, false)
const isPlanning = atom({ plugin: 'plan-progress', key: 'isPlanning' } as const, false)
const oldText = atom({ plugin: 'plan-progress', key: 'oldText' } as const, null)
const compactAt = atom({ plugin: 'plan-progress', key: 'compactAt' } as const, null)
const hasNumbers = atom({ plugin: 'plan-progress', key: 'hasNumbers' } as const, true)

const OWNER_TOOLS = new Set(['AskUserQuestion', 'ExitPlanMode'])
const RECORDS_KEY = 'steps'
const RECORDS_CAP = 2000
const NUMBERS_KEY = 'numbers'

const FULL = String.fromCharCode(0x25b0)
const EMPTY = String.fromCharCode(0x25b1)
const CELLS = 20

// Store key for the plan file a project root last exited plan mode with; the value is
// `{ path, session }` (0.4.0). A bare string is a 0.3.x entry and is ignored.
export const planKey = (root: string): string => `plan:${root}`
export type PlanEntry = { path: string; session: string }
export const asEntry = (v: unknown): PlanEntry | null => {
  if (typeof v !== 'object' || v === null) return null
  const o = v as { path?: unknown; session?: unknown }
  return typeof o.path === 'string' && o.path.length > 0 && typeof o.session === 'string'
    ? { path: o.path, session: o.session }
    : null
}

// A Bash command that commits: the moment a step is done.
export const isGitCommit = (command: string): boolean => /\bgit\b[^|;&]*\bcommit\b/.test(command)

// The reminder appended as tool-result context after a commit that moved no checkbox.
export const nudgeText = (p: Progress): string =>
  `plan-progress: plan ${p.done}/${p.total} in ${p.path} has not moved since the previous commit;` +
  ' tick `- [x]` with the Edit tool for each step that is done, or rewrite the steps if the plan changed.'

// Rule 26's two minutes (0.12.0): a session made up a check that no step named, pulled a system image for it, repaired it
// when it hung, and spent 50 minutes on a step without an estimate. A paragraph had forbidden that already. These lines come
// while it happens, each once for a step; none of them stops anything.
const MACHINE = new RegExp(
  '(?:^|[\\s;&|(])(?:' + [
    '(?:podman|docker|nerdctl)\\s(?:[^;&|]*\\s)?(?:run|pull|build|create|up|start)', 'buildah\\s+(?:from|bud|build|pull)',
    '(?:distrobox|toolbox)(?:\\s+|-)(?:create|enter|run)', 'systemd-nspawn', 'machinectl\\s+(?:start|pull-\\w+)',
    'qemu-system-\\w+', 'quickemu', 'virt-install', 'virsh\\s+(?:start|create)', 'vagrant\\s+up',
    '(?:lxc|incus)\\s+(?:launch|start)',
  ].join('|') + ')(?=\\s|$)',
)
export const startsMachine = (command: string): boolean => MACHINE.test(command)
// A step that speaks of one has asked for it.
export const namesMachine = (steps: string): boolean =>
  /\b(?:containers?|podman|docker|buildah|distrobox|toolbox|nspawn|qemu|vagrant|VMs?|virtual machines?)\b/i.test(steps)

const BARE_EVERY = 10
// The lines due after a command, and what has been said with them. `machine`: it started one, and no step names one.
export const stepLines = (
  p: Pick<Progress, 'now' | 'estimate'>, workMs: number, machine: boolean, before: Said | null,
): { lines: string[]; said: Said } => {
  const step = p.now ?? ''
  const now: Said = before !== null && before.step === step ? { ...before } : { step, twice: false, machine: false, bare: 0 }
  const min = Math.floor(workMs / 60000)
  const lines: string[] = []
  if (p.now !== null && p.estimate !== null && !now.twice && min >= 2 * p.estimate) {
    now.twice = true
    lines.push(`plan-progress: ${min} min of work on this step, estimated ~${p.estimate}. Name what you run that the plan ` +
      'does not ask for, and drop it; what it asks for goes on, with a new estimate in the progress line (rule 26).')
  }
  if (p.now !== null && p.estimate === null && min - now.bare >= BARE_EVERY) {
    now.bare = min
    lines.push(`plan-progress: ${min} min into a step without an estimate: "${step}". Write (~N min) on its line (rule 26).`)
  }
  if (machine && !now.machine) {
    now.machine = true
    lines.push('plan-progress: that command starts a container or a VM, or fetches an image for one, and no step of the plan ' +
      'names it. A check nobody asked for ends within two minutes or is one line in chat; the owner may have a real machine ' +
      'for it (rule 26).')
  }
  return { lines, said: now }
}

// Until the first tick: the plan's estimates against the fleet's measured median, so the
// estimates meet the calibration while they can still change (0.7.0; an adopter's session
// read the calibration sentence and still estimated about 5x high).
export const planTimeText = (p: Progress, med: number | null): string => {
  if (p.done > 0 || p.openEstimated === 0) return ''
  const open = p.total - p.done
  const head = ` Estimates total ${p.openEstimate} min over ${p.openEstimated} of ${open} steps`
  if (med === null) return `${head}; the fleet calibration line could not be read.`
  return `${head}; the measured fleet median (${med} of an estimate) puts the work at about ` +
    `${Math.max(1, Math.round(p.openEstimate * med))} min: re-estimate before the plan is approved.`
}

// `1 waiting: TASK 1572`: the open steps the work went past, the first of them by name.
export const waitingText = (p: Omit<Progress, 'path'>): string => `${p.waiting} waiting: ${p.waitingHead}`

// The system-prompt line that tells the model the mod is loaded and which file it reads.
export const composeText = (p: Progress, med: number | null = null): string =>
  `plan-progress mod is loaded and reads ${p.path}: done ${p.done} of ${p.total}` +
  (p.waiting > 0 ? `, ${waitingText(p)}` : '') +
  (p.now ? `, now: ${p.now}` : '') +
  (p.now && p.estimate === null ? ' (no estimate on this step; rule 26 wants `(~N min)` on each)' : '') +
  '. Tick `- [x]` there with the Edit tool as steps are done, never from the shell;' +
  ' a step taken out of order is marked `- [>]` while you work on it;' +
  ' /plan-checkpoint [compact] writes a Checkpoint block there.' + planTimeText(p, med)

// The version a CLAUDE.md is stamped with (`Standard: llm_slop_rules vX.Y.Z`), or null.
export const stampOf = (text: string): string | null => {
  const m = /^Standard: (?:llm_vibecoding_standard|llm_slop_rules) v(\d+\.\d+\.\d+)/m.exec(text)
  return m ? m[1] : null
}

export const semverLt = (a: string, b: string): boolean => {
  const x = a.split('.').map(Number)
  const y = b.split('.').map(Number)
  for (let i = 0; i < 3; i++) if (x[i] !== y[i]) return x[i] < y[i]
  return false
}

// The fleet median the CLAUDE.md template carries ("a step takes a median 0.08 of its
// estimate"), refreshed at each release from tools/research/plan_timing.py; null if absent.
export const medianOf = (template: string): number | null => {
  const m = /a median (\d+(?:\.\d+)?) of\s+its estimate/.exec(template)
  return m ? Number(m[1]) : null
}

// The line for a repo behind the standard: its session follows the current rules (0.7.0; a
// session in a repo stamped 1.0.0 planned without estimates while `make status` said behind). It says nothing of a handoff
// that waits (0.11.0, auditer's review): a file in the root does not prove who wrote it, and the repo's own CLAUDE.md says
// what a session does with one.
export const behindText = (stamp: string, current: string, dir: string): string =>
  `llm_slop_rules: this repo's CLAUDE.md is stamped v${stamp} and the standard is at v${current}. ` +
  `This session follows the current rules in ${dir}/README.md where they differ from the older ones in CLAUDE.md.`

// The estimate a step carries, the first `(~N min` in it (rule 26), or null. A note may follow
// the minutes inside the parentheses: `(~5 min, grown scope)` and `(~10 min, took 12; build
// wall 7.5 min)` read as 5 and 10 (0.7.0; 0.6.0 wanted `min)` and two adopters' ticks read as
// "no estimate on it").
export const estimateOf = (step: string): number | null => {
  const m = /\(~\s*(\d+)\s*min\b/.exec(step)
  return m ? Number(m[1]) : null
}

export type Item = { done: boolean; marked: boolean; head: string; text: string }

// The checklist items of a plan: each `- [ ]` / `- [x]` line, or `- [>]` for the step that is worked on, an open one
// (0.11.0), with the lines indented under it
// (wrapped text, sub-bullets), up to a blank line, another checkbox or a line indented no
// deeper. `head` is the checkbox line, `text` the whole item (0.7.0: plans wrapped at 100
// columns put `(~N min)` on a step's second line, which 0.6.0 never read).
export const itemsOf = (text: string): Item[] => {
  const out: Array<Item & { indent: number }> = []
  let cur: (Item & { indent: number }) | null = null
  for (const line of text.split('\n')) {
    const m = /^(\s*)- \[([ xX>])\]\s+(.+?)\s*$/.exec(line)
    if (m) {
      cur = { done: /[xX]/.test(m[2]), marked: m[2] === '>', head: m[3], text: m[3], indent: m[1].length }
      out.push(cur)
    } else if (cur !== null && line.trim() !== '' && line.length - line.trimStart().length > cur.indent) {
      cur.text += ' ' + line.trim()
    } else {
      cur = null
    }
  }
  return out.map(({ done, marked, head, text: t }) => ({ done, marked, head, text: t }))
}

// Where the work is: the marked step, else the first open one after the last ticked, else the first open one. Other open
// steps before it, or before the last ticked one, were left behind (0.11.0, an adopter: a refused step stayed open, and
// the band named it for 90 minutes while seven later ones were done; its owner took the session for stuck).
export const placeOf = (items: Item[]): { now: Item | null; waiting: Item[] } => {
  const last = items.reduce((at, item, i) => (item.done ? i : at), -1)
  const now = items.find(i => i.marked) ?? items.slice(last + 1).find(i => !i.done) ?? items.find(i => !i.done) ?? null
  const end = Math.max(last, now === null ? -1 : items.indexOf(now))
  return { now, waiting: items.slice(0, end).filter(i => !i.done && i !== now) }
}

// A step's name in a few words: what stands before its estimate, cut at a word.
export const shortHead = (head: string): string => {
  const name = head.split(/ \(~/)[0]
  return name.length <= 32 ? name : `${name.slice(0, 32).replace(/\s+\S*$/, '')} ...`
}

export const parse = (text: string): Omit<Progress, 'path'> => {
  const items = itemsOf(text)
  const open = items.filter(i => !i.done)
  const { now, waiting } = placeOf(items)
  const ests = open.map(i => estimateOf(i.text)).filter((e): e is number => e !== null)
  return {
    done: items.length - open.length,
    total: items.length,
    now: now === null ? null : now.head.slice(0, 60),
    waiting: waiting.length,
    waitingHead: waiting.length > 0 ? shortHead(waiting[0].head) : null,
    estimate: now === null ? null : estimateOf(now.text),
    openEstimate: ests.reduce((a, e) => a + e, 0),
    openEstimated: ests.length,
  }
}

export type OpenStep = { key: string; est: number | null }

// The open steps of a plan, in order: a key to recognise each later, and its estimate.
export const openStepsOf = (text: string): OpenStep[] =>
  itemsOf(text).filter(i => !i.done).map(i => ({ key: i.head.slice(0, 60), est: estimateOf(i.text) }))

const min1 = (ms: number): number => Math.round(ms / 6000) / 10

// The line the model reads after a tick: what the step took against its estimate, the owner's
// wait apart, and the plan's ratio so far (Garikaparthi 2026: feeding errors back cut an
// overestimate from 13.2x to 2.3x).
export const tickNote = (workMin: number, waitMin: number, est: number | null, planRatio: number | null): string => {
  const ratio = est !== null && est > 0 ? ` against ~${est} (${(workMin / est).toFixed(2)}x)` : ' (no estimate on it)'
  const plan = planRatio !== null ? `; this plan so far ${planRatio.toFixed(2)}x of its estimates` : ''
  return `plan-progress: that step took ${workMin.toFixed(1)} min of work${ratio} and ${waitMin.toFixed(1)} min ` +
    `waiting on the owner${plan}. Rule 26: a miss beyond 2x either way is one clause of your next progress ` +
    'line; re-estimate the rest.'
}

// `form` 2 (0.11.0): `work` counts from the tick before. Records without one counted from when the first open step of the
// file came up, so one step left open charged all its time to each later one; `plan_timing.py --from-mod` leaves them out.
export type StepRecord = { form: 2; at: string; model: string; n: number; est: number | null; work: number; wait: number;
  host: number }

// An unearned tick is refused (0.8.0; mediadb's handoff of 2026-12-09 ask 1: steps were ticked
// in a row, each ahead of its work). A tick is a plan-file Edit or Write that turns open steps
// into done ones. Refused: two or more steps in one edit; a tick with no other tool call since
// the previous tick; a tick under a minute of work on the step. "A second tick in one turn", as
// asked, would refuse every tick after the first of an unattended plan, which runs in one turn:
// the call count stands for it. A ticked line carrying `(early: <why>)` passes every test.
export const EARLY = /\(early: [^)\s][^)]*\)/
export const MIN_WORK_MS = 60000

// The items `after` shows done that `before` showed open, matched by their checkbox line's text.
export const tickedBy = (before: string, after: string): Item[] => {
  const was = new Set(itemsOf(before).filter(i => !i.done).map(i => i.head))
  return itemsOf(after).filter(i => i.done && was.has(i.head))
}

// The text the refusal quotes: the step's `done when` when it has one, else the whole item.
export const doneWhenOf = (text: string): string => {
  const m = /done[ -]when:?\s*(.+)$/i.exec(text)
  const t = (m ? m[1] : text).trim()
  return t.length > 240 ? `${t.slice(0, 237)}...` : t
}

// The refusal for a tick, or null when it is earned (or carries a reason).
export const tickRefusal = (ticked: Item[], workMs: number | null, callsSince: number | null): string | null => {
  if (ticked.length === 0 || ticked.every(i => EARLY.test(i.text))) return null
  const why: string[] = []
  if (ticked.length > 1) why.push(`ticks ${ticked.length} steps in one edit`)
  if (callsSince === 0) why.push('follows the previous tick with no other tool call between')
  if (workMs !== null && workMs < MIN_WORK_MS) why.push(`comes ${Math.round(workMs / 1000)} s into the step`)
  if (why.length === 0) return null
  return `plan-progress: tick refused: it ${why.join(', and ')}. The step reads: "${doneWhenOf(ticked[0].text)}". ` +
    'Tick it when that is true, one step per edit; a step already done gets `(early: <why>)` on its line.'
}

// The plan file's text after an Edit (`old_string` -> `new_string`, once or every time) or a
// Write; null when the edit would not apply, which the tool itself then reports.
export const afterEdit = (text: string, old: string, neu: string, all: boolean): string | null => {
  if (old.length === 0 || !text.includes(old)) return null
  return all ? text.split(old).join(neu) : text.replace(old, () => neu)
}

// `(~20 min, 7 in)`: the current step's estimate and the minutes since the tick before it.
export const timing = (estimate: number | null, sinceMs: number | null, nowMs: number): string => {
  const parts: string[] = []
  if (estimate !== null) parts.push(`~${estimate} min`)
  if (sinceMs !== null) parts.push(`${Math.max(0, Math.round((nowMs - sinceMs) / 60000))} in`)
  return parts.length > 0 ? ` (${parts.join(', ')})` : ''
}

export type CheckpointMeta = { date: string; commit: string | null }

// The block /plan-checkpoint writes under the plan's title: what a session needs after a
// compaction, so it re-reads the plan file instead of DESIGN and the journal.
export const checkpointBlock = (text: string, meta: CheckpointMeta): string => {
  const p = parse(text)
  const done: string[] = []
  for (const line of text.split('\n')) {
    const m = /^\s*- \[[xX]\]\s+(.+?)\s*$/.exec(line)
    if (m) done.push(m[1].slice(0, 60))
  }
  const left = p.waiting > 0 ? `${waitingText(p)}; ` : ''
  return [
    `## Checkpoint (${meta.date})`,
    `- done ${p.done} of ${p.total}; ${left}now: ${p.now ?? 'all steps done'}`,
    `- ${meta.commit === null ? 'not a git work tree' : `last commit ${meta.commit}`}`,
    `- done steps: ${done.length > 0 ? done.join('; ') : 'none'}`,
    '- tick with the Edit tool, never from the shell',
    '',
  ].join('\n')
}

// Replace an existing Checkpoint block, or insert one right after the title line.
export const applyCheckpoint = (text: string, block: string): string => {
  const lines = text.split('\n')
  const start = lines.findIndex(l => l.startsWith('## Checkpoint ('))
  if (start >= 0) {
    let end = lines.findIndex((l, i) => i > start && l.startsWith('## '))
    if (end < 0) end = lines.length
    return [...lines.slice(0, start), ...block.split('\n'), ...lines.slice(end)].join('\n')
  }
  const title = lines.findIndex(l => l.startsWith('# '))
  const at = title >= 0 ? title + 1 : 0
  return [...lines.slice(0, at), '', ...block.split('\n'), ...lines.slice(at)].join('\n')
}

const COMPACT_INSTRUCTIONS =
  'Keep: the plan file path and its Checkpoint block verbatim, the current step, the open ' +
  'questions, the decision ids and files the plan touched. Drop: tool outputs, file ' +
  'contents, exploration and dead ends. The next turn re-reads the plan file first.'

export const bar = (done: number, total: number, cells = CELLS): string => {
  const filled = total > 0 ? Math.round((done / total) * cells) : 0
  return FULL.repeat(filled) + EMPTY.repeat(cells - filled)
}

// 0.13.0: a session changed its plan with a shell command, and Claude Code refused the next Write of it ("File has been
// modified since read"), 81 times on one PC. Twenty times the approval was asked for in the same message, and the owner read
// the old plan. An Edit never failed this way, and about half of the Writes were forgiven, by a rule that cannot be seen from
// here. So the mod acts on the failure itself: it reads the file, which counts as the session's read, and sends the same
// Write again. Only while nobody else has changed the plan: words the owner put there are for the session to read.
type Answer = Pick<ToolCallResult, 'deny' | 'isError' | 'text'> & { result?: unknown }
export const failed = (ran: Answer): boolean => ran.deny !== undefined || ran.isError === true
export const isStale = (ran: Answer): boolean =>
  failed(ran) && `${ran.deny ?? ''}${ran.text ?? ''}`.includes('modified since read')

// Commands that read. One that is not in the list may write: a change that comes with it is taken for the session's.
const READERS = new Set(('[ awk basename cat cd cksum cmp column cut date diff dirname du echo egrep false fgrep file fold ' +
  'for git grep head jq less ls md5sum more nl od printf pwd realpath rg sed sha256sum shasum sleep sort stat tail test tr ' +
  'true uniq wc xxd').split(' '))
const SHELL_WORD = /^(?:\w+=.*|\$|!|if|then|elif|else|fi|while|until|do|done|time|command)$/

// The command names the plan's file and can write it, so a change that comes with it is the session's. One that only reads it
// changed nothing: what is new on the disk after it somebody else wrote (0.13.1, auditer's review). A `sed -i`, a `>` into the
// plan or into what cannot be read from here, and every program the list does not hold can write.
export const writesPlan = (command: string, plan: string): boolean => {
  const base = plan.split('/').pop() ?? plan
  if (!command.includes(base)) return false
  const bare = command.replace(/'[^']*'|"(?:[^"\\]|\\.)*"/g, 'Q').replace(/\d*>&\d/g, ' ')
  if ([...bare.matchAll(/>+\|?\s*(\S*)/g)].some(m => m[1].includes(base) || /[Q$]|^$/.test(m[1]))) return true
  return bare.split(/[;|&\n(){}`]+/).some(part => {
    const words = part.trim().split(/\s+/).filter(w => !SHELL_WORD.test(w))
    const name = (words[0] ?? '').split('/').pop() ?? ''
    if (name === '') return false
    return !READERS.has(name) || (name === 'sed' && words.some(w => /^(?:-[a-zA-Z]*i|--in-place)/.test(w)))
  })
}

// What a session is told whose Write would go over somebody else's words.
export const foreignText = (path: string): string =>
  `plan-progress: ${path} was not written. Somebody else changed it since you read it, the owner most likely. Read the whole ` +
  'file, keep what they wrote, then write it again.'

// The lines that a Read brought, by what it says itself, or null when it brought no text ("unchanged since the last read").
type Lines = { from: number; to: number; total: number }
export const linesOf = (ran: Answer): Lines | null => {
  const file = (ran.result as { file?: { startLine?: unknown; numLines?: unknown; totalLines?: unknown } } | undefined)?.file
  const { startLine: from, numLines: count, totalLines: total } = file ?? {}
  if (typeof from !== 'number' || typeof count !== 'number' || typeof total !== 'number') return null
  return { from, to: from + count - 1, total }
}

// What a session is told that read a part of a plan with somebody else's words in it.
export const unreadText = (path: string, line: number): string =>
  `plan-progress: somebody else changed ${path}, and this Read has not shown you all of it. Read it with offset ${line} and ` +
  'a limit, page after page to its end; until then a Write of it is refused.'

// Why the owner is not asked to approve what lies on the disk, or null. The third reason is given once: a plan may be meant
// as it is.
export const askRefusal = (path: string, text: string | null, hasFailedLast: boolean, old: string | null): string | null => {
  const head = 'plan-progress: the owner was not asked, they would have read an old plan. '
  if (hasFailedLast) {
    return `${head}The last write of ${path} failed. Read the file, write the plan again, and ask in a later message than ` +
      'the write, once its result says it worked.'
  }
  const items = text === null ? [] : itemsOf(text)
  if (items.length > 0 && items.every(i => i.done)) {
    return `${head}All ${items.length} steps in ${path} are done, so that is the finished plan. Read it, write the new plan ` +
      'over it, and ask in a later message.'
  }
  if (text !== null && text === old) {
    return `${head}${path} is what it was before this planning began, or what the owner said no to. Write the plan, then ` +
      'ask. If it is meant as it is, ask again: the next call goes through.'
  }
  return null
}

const kilo = (n: number): string =>
  n < 1000 ? `${n}` : n < 999500 ? `${Math.round(n / 1000)}k` : `${(n / 1e6).toFixed(1).replace(/\.0$/, '')}M`

// `235k, 37% until auto-compact | 5h 12% | 7d 30%` (0.13.0). `at`: the tokens at which Claude Code compacts, 0 when it does
// not, null while that is unknown. What Claude Code does not say is left out.
export const numbersText = (usage: Pick<SessionUsage, 'context' | 'rateLimits'>, at: number | null): string => {
  const { tokens, window } = usage.context
  const parts: string[] = []
  if (tokens !== undefined && at !== null && at > 0) {
    parts.push(`${kilo(tokens)}, ${Math.max(0, Math.round(100 * (1 - tokens / at)))}% until auto-compact`)
  } else if (tokens !== undefined) {
    parts.push(`${kilo(tokens)} of ${kilo(window)}`)
  }
  for (const [kind, name] of [['five_hour', '5h'], ['seven_day', '7d']]) {
    const limit = usage.rateLimits.find(l => l.kind === kind)
    if (limit !== undefined) parts.push(`${name} ${Math.round(limit.percentUsed)}%`)
  }
  return parts.join(' | ')
}

// A clock failure must never hide the band: null means "no timing".
const nowMs = async ($: Engine): Promise<number | null> => {
  try {
    return await $.clock.now()
  } catch {
    return null
  }
}

const sessionId = async ($: Engine): Promise<string | null> => {
  try {
    return await $.session.id()
  } catch {
    return null
  }
}

// Session state first, then the store entry for this project root; both count only for the
// session that exited plan mode (a /clear or a new session in the same directory starts blank).
const planFile = async ($: Engine): Promise<string | null> => {
  const id = await sessionId($)
  const inState = await read($, planPath)
  if (inState) {
    const owner = await read($, planSession)
    if (id === null || owner === id) return inState
    await update($, planPath, () => null)
    await update($, planSession, () => null)
  }
  if (id === null) return null
  try {
    const entry = asEntry(await $.store.get(planKey(await $.session.root())))
    if (entry && entry.session === id) {
      await update($, planPath, () => entry.path)
      await update($, planSession, () => id)
      return entry.path
    }
  } catch {
    return null
  }
  return null
}

// A tick closes the steps that left the open list: work = the time since the tick before (or
// the plan's start) minus the owner's wait; one record to the store, one note for the model.
const closeUnit = async ($: Engine, closed: OpenStep[]): Promise<string | null> => {
  const t = await nowMs($)
  const start = await read($, nowSince)
  if (t === null || start === null) return null
  const wait = await read($, waitMs)
  const host = await read($, hostMs)
  const work = Math.max(0, t - start - wait)
  const est = closed.every(c => c.est !== null) ? closed.reduce((a, c) => a + (c.est ?? 0), 0) : null
  if (est !== null && est > 0) {
    await update($, planEst, v => v + est)
    await update($, planWork, v => v + work / 60000)
  }
  const pe = await read($, planEst)
  const pw = await read($, planWork)
  await update($, waitMs, () => 0)
  await update($, hostMs, () => 0)
  let model = '?'
  try {
    model = await $.session.model()
  } catch {
    model = '?'
  }
  const rec: StepRecord = { form: 2, at: new Date(t).toISOString().slice(0, 16), model, n: closed.length, est,
    work: min1(work), wait: min1(wait), host: min1(host) }
  try {
    const old = await $.store.get(RECORDS_KEY)
    const list = Array.isArray(old) ? old : []
    await $.store.set(RECORDS_KEY, [...list, rec].slice(-RECORDS_CAP))
  } catch {
    // the note still reaches the model
  }
  return tickNote(min1(work), min1(wait), est, pe > 0 ? pw / pe : null)
}

// The point where Claude Code compacts, which it works out from the whole conversation: asked once, then after each turn.
const learnCompact = async ($: Engine): Promise<void> => {
  try {
    const { breakdown } = (await $.session.usage({ breakdown: 'summary' })).context
    if (breakdown === undefined) return
    const at = breakdown.isAutoCompactEnabled ? breakdown.autoCompactThreshold ?? null : 0
    await update($, compactAt, () => at)
  } catch {
    // the numbers go without it
  }
}

// The entry under the prompt: the plan's count, then the numbers.
const showStatus = async ($: Engine): Promise<void> => {
  const p = await read($, progress)
  const parts = p === null ? [] : [`plan ${p.done}/${p.total}`]
  if (await read($, hasNumbers)) {
    try {
      if ((await read($, compactAt)) === null) await learnCompact($)
      const numbers = numbersText(await $.session.usage(), await read($, compactAt))
      if (numbers !== '') parts.push(numbers)
    } catch {
      // no numbers here
    }
  }
  $.ui.status(parts.length > 0 ? parts.join(' | ') : undefined)
}

const refresh = async ($: Engine): Promise<string | null> => {
  const path = await planFile($)
  if (!path) {
    await update($, progress, () => null)
    await showStatus($)
    return null
  }
  try {
    const text = await $.fs.read(path)
    const p = parse(text)
    const value: Progress | null = p.total > 0 ? { path, ...p } : null
    const before = await read($, progress)
    const wasOpen = await read($, openSteps)
    const nowOpen = openStepsOf(text)
    let note: string | null = null
    const ticked = before !== null && value !== null && before.path === value.path && value.done > before.done
    if (wasOpen && ticked) {
      const closed = wasOpen.filter(s => !nowOpen.some(n => n.key === s.key))
      if (closed.length > 0) note = await closeUnit($, closed)
    }
    await update($, openSteps, () => nowOpen)
    if (value === null) await update($, nowSince, () => null)
    else if (before === null || before.path !== value.path || ticked) {
      // One clock, from tick to tick, whichever step is current: the records add up to the time that passed (0.11.0).
      const t = await nowMs($)
      await update($, nowSince, () => t)
      await update($, waitMs, () => 0)
      await update($, hostMs, () => 0)
    }
    await update($, progress, () => value)
    await showStatus($)
    return note
  } catch {
    await update($, progress, () => null)
    await showStatus($)
    return null
  }
}

// Whose tick is counted: any file of the plan's name, for the path can be written in more than one way.
const onWrite = async ($: Engine, filePath: string | undefined): Promise<string | null> => {
  if ((await asPlan($, filePath)) !== null) return refresh($)
  await showStatus($)
  return null
}

const textOf = async ($: Engine, path: string): Promise<string | null> => {
  try {
    return await $.fs.read(path)
  } catch {
    return null
  }
}

// The plan's path when this file is the plan itself, else null: another file of that name is none of it (0.13.1). The same
// file can be written in another way, over a link or with `..` in it, and then no guard ran: `test` is asked (0.13.2), and
// before a change whatever the name is, since a link can have any. A Read is asked by the name first: it changes nothing, and
// there are many (0.13.3, auditer's review).
const asPlan = async ($: Engine, filePath: string | undefined, isRead = false): Promise<string | null> => {
  const plan = await planFile($)
  if (filePath === undefined || plan === null || filePath === plan) return filePath === plan ? plan : null
  if (isRead && filePath.split('/').pop() !== plan.split('/').pop()) return null
  try {
    return (await $.process.run(['test', filePath, '-ef', plan])).exitCode === 0 ? plan : null
  } catch {
    return null
  }
}

// Before a call: a text that is not the one the session left there is somebody else's.
const lookForOthers = async ($: Engine, plan: string): Promise<void> => {
  const last = await read($, seen)
  if (last === null || (await read($, touching)) > 0) return
  const text = await textOf($, plan)
  if (text !== null && text !== last) await update($, isForeign, () => true)
}

// After a good Read: does the session know now what stands there? Only this clears somebody else's words. It counts what came
// back and not what was asked for, since Claude Code gives the first page of a long file; pages read one after the other count
// together while the file stays as it is, and a text that changed during the Read counts as not read (0.13.2, auditer's
// review). Answers what the session has to be told, or null.
const markRead = async ($: Engine, plan: string, before: string | null, ran: Answer): Promise<string | null> => {
  const text = await textOf($, plan)
  const lines = linesOf(ran)
  const old = await read($, pages)
  const upTo = old !== null && old.text === text ? old.upTo : 0
  if (text === null || text !== before || lines === null) {
    return (await read($, isForeign)) ? unreadText(plan, upTo + 1) : null
  }
  const now = lines.from <= upTo + 1 ? Math.max(upTo, lines.to) : upTo
  if (now < lines.total) {
    await update($, pages, () => ({ text, upTo: now }))
    return (await read($, isForeign)) ? unreadText(plan, now + 1) : null
  }
  await update($, pages, () => null)
  await update($, seen, () => text)
  await update($, isForeign, () => false)
  return null
}

// After a shell command of the session that can write the plan: what it left there is the session's.
const markOwn = async ($: Engine, plan: string): Promise<void> => {
  if ((await read($, seen)) === null) return
  const text = await textOf($, plan)
  await update($, seen, () => text)
}

// After an Edit or a Write. What the session knows is what it wrote itself, never what the disk holds then: a line of the
// owner's counted as read after the next Edit, and a Write went over it (0.13.1, auditer's review).
const afterPlanWrite = async ($: Engine, ran: Answer, wrote: (known: string | null) => string | null): Promise<void> => {
  const isBad = failed(ran)
  await update($, hasFailed, () => isBad)
  if (isBad) return
  const now = wrote(await read($, seen))
  if (now !== null) await update($, seen, () => now)
}

// Before a plan-file Edit or Write: the refusal when it ticks unearned, else null. Counts the
// call: a tick resets the count, any other call adds one.
const checkTick = async ($: Engine, target: string | null, next: (text: string) => string | null):
  Promise<string | null> => {
  if (target === null) {
    await update($, callsSinceTick, v => (v === null ? null : v + 1))
    return null
  }
  const before = await $.fs.read(target)
  const after = next(before)
  const ticked = after === null ? [] : tickedBy(before, after)
  if (ticked.length === 0) {
    await update($, callsSinceTick, v => (v === null ? null : v + 1))
    return null
  }
  const t = await nowMs($)
  const start = await read($, nowSince)
  const work = t === null || start === null ? null : t - start - (await read($, waitMs))
  const refusal = tickRefusal(ticked, work, await read($, callsSinceTick))
  if (refusal === null) await update($, callsSinceTick, () => 0)
  return refusal
}

// git asked by the mod itself, unseen: the repo's settings start no file watcher and no signature check (0.10.0, auditer's
// review). Never `status` or `diff`: they start the filters those settings name, and nothing switches these off (0.11.0).
// As tools/git-read.sh: no fetch of what a partial clone lacks, which starts a program too, and no answer about another
// repo that git's own variables name (0.12.0).
const GIT_OWN = ['GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE', 'GIT_COMMON_DIR', 'GIT_OBJECT_DIRECTORY',
  'GIT_ALTERNATE_OBJECT_DIRECTORIES', 'GIT_NAMESPACE', 'GIT_PREFIX']
export const gitRead = (...args: string[]): string[] =>
  ['env', ...GIT_OWN.flatMap(name => ['-u', name]), 'GIT_NO_LAZY_FETCH=1', 'GIT_OPTIONAL_LOCKS=0', 'git',
    '-c', 'log.showSignature=false', '-c', 'core.fsmonitor=false', '-c', 'core.hooksPath=/dev/null', ...args]

const writeCheckpoint = async ($: Engine, compact: boolean): Promise<string> => {
  const path = await planFile($)
  if (!path) return 'plan-checkpoint: no plan file known (no plan-mode exit seen in this project yet)'
  const date = new Date(await $.clock.now()).toISOString().slice(0, 16).replace('T', ' ')
  let commit: string | null = null
  try {
    const log = await $.process.run(gitRead('log', '-1', '--format=%h'))
    if (log.exitCode === 0) commit = log.stdout.trim()
  } catch {
    commit = null
  }
  await lookForOthers($, path)
  const text = await textOf($, path)
  if (text === null) return `plan-checkpoint: cannot read ${path}`
  const block = checkpointBlock(text, { date, commit })
  const whole = applyCheckpoint(text, block)
  await $.fs.write(path, whole)
  if ((await read($, seen)) !== null) await update($, seen, () => whole)
  await update($, checkpointAt, () => date)
  await refresh($)
  let tail = ''
  if (compact) {
    try {
      await $.session.compact({ instructions: COMPACT_INSTRUCTIONS })
      tail = '\ncompacted with the checkpoint instructions; re-read the plan file first'
    } catch {
      tail = '\ncompaction was refused here; run /compact by hand'
    }
  }
  return `${block}written to ${path}${tail}`
}

// The lines about the step under way, after a command that ticked nothing (0.12.0).
const stepNotes = async ($: Engine, p: Progress, command: string, t: number | null): Promise<string[]> => {
  const since = await read($, nowSince)
  let machine = startsMachine(command)
  if (machine) {
    try {
      machine = !namesMachine(itemsOf(await $.fs.read(p.path)).map(i => i.text).join('\n'))
    } catch {
      machine = false
    }
  }
  const work = t === null || since === null ? 0 : t - since - (await read($, waitMs))
  const due = stepLines(p, work, machine, await read($, said))
  await update($, said, () => due.said)
  return due.lines
}

// Where the standard's checkout is: the option, or llm_slop_rules beside the root.
export const standardDirOf = (root: string, option: unknown): string =>
  typeof option === 'string' && option.length > 0
    ? option.replace(/\/+$/, '')
    : `${root.replace(/\/+$/, '').replace(/\/[^/]*$/, '')}/llm_slop_rules`

// Walks the session's own cgroup up to the root and prints the first memory.max that is a number, else `max`; nothing
// where there is no such tree (no Linux, no cgroup v2).
const CAP_SCRIPT =
  'p=$(sed -n "s/^0:://p" /proc/self/cgroup 2>/dev/null); s=; while [ -n "$p" ]; do ' +
  'm=$(cat "/sys/fs/cgroup$p/memory.max" 2>/dev/null) && s=max; ' +
  'case $m in ""|max) ;; *) echo "$m"; exit ;; esac; p=${p%/*}; done; echo "$s"'

// Rule 35 starts from a cap the session may or may not have, and no session looked (0.9.0: one without any repeated a
// test 60 times and stalled the PC).
export const UNCAPPED_TEXT =
  'llm_slop_rules: this session runs without a memory cap, so every command that can grow with its input ' +
  'carries its own, a test in a loop or several runs at once above all (rule 35). A cap is the owner\'s choice: ' +
  '`make memory-cap` prints one for this PC.'

const hasNoCap = async ($: Engine): Promise<boolean> => {
  try {
    const said = await $.process.run(['sh', '-c', CAP_SCRIPT])
    return said.stdout.trim() === 'max'
  } catch {
    return false
  }
}

// A folder beside the project is the standard's only when it is a real one of the user's that nobody else can write to or swap:
// beside a project in /tmp anybody can put one, and the session is told to follow its README (0.13.1). A link is asked for
// itself and not for its end, which can be the user's own (0.13.2, auditer's review). An option was typed, so it stands.
// `ours` is that of the standard's release/scripts/own-folder, word for word (0.13.4, 0.13.5: all that lies in it is asked).
const MINE = `
  ours() ( set -f; CDPATH=;
  u=$(id -u); n=$(id -un); k=$(id -g); g=; s=; e=; w='^.....w....[+]';
  case $(uname) in Linux) ;; Darwin) e=e; w='^ +[0-9]+: .* allow ' ;; *) w='^..........[+]' ;; esac;
  [ -n "$n" ] && [ "$n" != "$u" ] && [ "$(id -gn)" = "$n" ] && { getent group "$k"; getent passwd; :; } 2>/dev/null |
  awk -F: -v k="$k" -v n="$n" 'NF == 4 && $3 == k && $4 != "" && $4 != n ||
  NF == 7 && $4 == k && $1 != n && $3 { x = 1 } END { exit x }' && g="! -group $k";
  free() { p=$1; shift; {
  find "$p" "$@" '(' ! -user 0 ! -user "$u" -o $s '(' -perm -0002 -o -perm -0020 $g ')' ')' -print || echo "$p";
  find "$p" "$@" $s -exec ls -ld$e {} + | awk -v w="$w" '!/^ +[0-9]+: / { l = $0 }
  $0 ~ w { for (i = 0; i < 8; i++) sub(/^[^ ]+ +/, "", l); print l; exit }';
  } 2>/dev/null | head -n 1; };
  [ "$2" = build ] || [ -n "$(find "$1" -prune -type d -user "$u" 2>/dev/null)" ] || exit 1;
  a=$(cd -P "$1" 2>/dev/null && pwd -P) || exit 1;
  if [ "$2" = alone ]; then o=$(free "$a" -prune);
  else o=$(free "$a" -path '*/.git/objects' -prune -o ! -type l); fi;
  [ "$2" = build ] || s='! -perm -1000';
  while [ -z "$o" ]; do [ "$a" != / ] || exit 0; a=$(dirname "$a"); o=$(free "$a" -prune); done;
  printf %s "$o" | LC_ALL=C tr -c ' -~' '?'; exit 1
  )
  ours "$1" ''`
const isTheirs = async ($: Engine, dir: string, option: unknown): Promise<boolean> => {
  if (typeof option === 'string' && option.length > 0) return true
  try {
    return (await $.process.run(['sh', '-c', MINE, 'sh', dir])).exitCode === 0
  } catch {
    return false
  }
}

// Read once per session start: the repo's stamp against the standard's VERSION, and the fleet
// median from the template. Any read that fails leaves the line out (median: says so).
const loadStandard = async ($: Engine, option: unknown): Promise<void> => {
  let root: string
  try {
    root = await $.session.root()
  } catch {
    return
  }
  const dir = standardDirOf(root, option)
  const isKnown = await isTheirs($, dir, option)
  try {
    await update($, median, () => null)
    if (!isKnown) throw new Error('no folder of the user')
    const tpl = await $.fs.read(`${dir}/templates/CLAUDE.md`)
    const med = medianOf(tpl)
    await update($, median, () => med)
  } catch {
    // no template: the plan-time line says the calibration could not be read
  }
  try {
    await update($, behind, () => null)
    await update($, uncapped, () => false)
    const stamp = stampOf(await $.fs.read(`${root}/CLAUDE.md`))
    if (stamp === null) return
    const none = await hasNoCap($)
    await update($, uncapped, () => none)
    if (root.replace(/\/+$/, '') === dir || !isKnown) return
    const cur = (await $.fs.read(`${dir}/VERSION`)).trim()
    if (/^\d+\.\d+\.\d+$/.test(cur) && semverLt(stamp, cur)) {
      const text = behindText(stamp, cur, dir)
      await update($, behind, () => text)
    }
  } catch {
    // not an adopter, or no checkout of the standard: no line
  }
}

export const register: Register = (on, options) => {
  on('session.start', async ($, e, next) => {
    await loadStandard($, options.standardDir)
    try {
      const kept = await $.store.get(NUMBERS_KEY)
      await update($, hasNumbers, () => kept !== 'off')
    } catch {
      // shown, as without a choice
    }
    await $.command.register({
      name: 'plan-progress',
      description: 'Show or hide the plan progress band and print the current line; "numbers" shows or hides the tokens',
      argumentHint: '[numbers]',
    })
    await $.command.register({
      name: 'plan-checkpoint',
      description: 'Write a Checkpoint block into the plan file; "compact" also compacts with it',
      argumentHint: '[compact]',
    })
    await refresh($)
    return next(e)
  })

  on('command.run', { command: 'plan-progress' }, async ($, e) => {
    if (e.args.trim() === 'numbers') {
      const isOn = !(await read($, hasNumbers))
      await update($, hasNumbers, () => isOn)
      await $.store.set(NUMBERS_KEY, isOn ? 'on' : 'off')
      await showStatus($)
      return { text: `the tokens and limits under the prompt are ${isOn ? 'shown' : 'hidden'}, in new sessions too` }
    }
    const hidden = await read($, isHidden)
    await update($, isHidden, () => !hidden)
    await refresh($)
    const p = await read($, progress)
    const left = p !== null && p.waiting > 0 ? `, ${waitingText(p)}` : ''
    const now = p !== null && p.now ? `, now: ${p.now}` : ''
    const line = p ? `plan ${p.done}/${p.total}${left}${now} (${p.path})` : 'no checklist in a plan file'
    return { text: `${hidden ? 'shown' : 'hidden'}; ${line}` }
  })

  on('command.run', { command: 'plan-checkpoint' }, async ($, e) => {
    const text = await writeCheckpoint($, e.args.trim() === 'compact')
    return { text }
  })

  on('prompt.attachment', async ($, e, next) => {
    if (
      (e.type === 'plan_mode_exit' || e.type === 'plan_mode_reentry' || e.type === 'plan_mode') &&
      e.detail !== undefined &&
      typeof e.detail.planFilePath === 'string' &&
      e.detail.planFilePath.length > 0
    ) {
      const path = e.detail.planFilePath
      const id = await sessionId($)
      if ((await read($, planPath)) !== path || (await read($, planSession)) !== id) {
        await update($, seen, () => null)
        await update($, isForeign, () => false)
        await update($, isPlanning, () => false)
      }
      await update($, planPath, () => path)
      await update($, planSession, () => id)
      await update($, doneAtLastCommit, () => null)
      await update($, callsSinceTick, () => null)
      await update($, said, () => null)
      await update($, openSteps, () => null)
      await update($, planEst, () => 0)
      await update($, planWork, () => 0)
      await update($, waitMs, () => 0)
      await update($, hostMs, () => 0)
      // The step under way starts at the notice: the drafting before the approval and the
      // dialog are not its work (0.7.0; 0.6.0 zeroed the wait here and kept the old start, so
      // an adopter's step 1 read 3.5 min against 0.8 by its own stamps).
      const t = await nowMs($)
      await update($, nowSince, () => t)
      await update($, idleFrom, () => null)
      try {
        if (id !== null) await $.store.set(planKey(await $.session.root()), { path, session: id })
      } catch {
        // the band still works for this session
      }
      // The notice comes again and again while planning goes on; the plan of before is what stood there at the first one.
      if (e.type === 'plan_mode_exit') {
        await update($, isPlanning, () => false)
        await update($, oldText, () => null)
      } else if (!(await read($, isPlanning))) {
        const old = await textOf($, path)
        await update($, isPlanning, () => true)
        await update($, oldText, () => old)
        await update($, hasFailed, () => false)
      }
      await refresh($)
    }
    return next(e)
  })

  // Never in the way of an edit: a failure in the bookkeeping passes the call through. An
  // unearned tick is refused before it runs (0.8.0).
  on('tool.call', { tool: 'Edit' }, async ($, e, next) => {
    const plan = await asPlan($, e.file_path)
    const refusal = await checkTick($, plan, text => afterEdit(text, e.old_string, e.new_string, e.replace_all === true))
    if (refusal !== null) return { deny: refusal }
    if (plan !== null) await lookForOthers($, plan)
    const ran = await next(e)
    if (plan !== null) {
      await afterPlanWrite($, ran, known =>
        known === null ? null : afterEdit(known, e.old_string, e.new_string, e.replace_all === true))
    }
    const note = await onWrite($, e.file_path)
    if (note === null || 'deny' in ran || ran.isError) return ran
    return { ...ran, context: [...(ran.context ?? []), note] }
  }).catch(($, e, next) => next(e))
  on('tool.call', { tool: 'Write' }, async ($, e, next) => {
    const plan = await asPlan($, e.file_path)
    const refusal = await checkTick($, plan, () => e.content)
    if (refusal !== null) return { deny: refusal }
    if (plan !== null) await lookForOthers($, plan)
    if (plan !== null && (await read($, isForeign))) {
      await update($, hasFailed, () => true)
      return { deny: foreignText(plan) }
    }
    const known = plan === null ? null : await read($, seen)
    let ran = await next(e)
    // The second try, while the plan is what the session knows. The Read counts as the session's own with Claude Code, which
    // then lets a Write through: so the disk is asked again behind it, and words that came in between are somebody else's.
    if (plan !== null && known !== null && isStale(ran)) {
      const isSame = async (): Promise<boolean> => (await textOf($, plan)) === known
      if (!(await isSame())) await update($, isForeign, () => true)
      else if (!failed(await $.tool.call({ tool: 'Read', file_path: e.file_path }))) {
        if (await isSame()) ran = await next(e)
        else {
          await update($, isForeign, () => true)
          ran = { deny: foreignText(plan) }
        }
      }
    }
    if (plan !== null) await afterPlanWrite($, ran, () => e.content)
    const note = await onWrite($, e.file_path)
    if (note === null || 'deny' in ran || ran.isError) return ran
    return { ...ran, context: [...(ran.context ?? []), note] }
  }).catch(($, e, next) => next(e))
  on('tool.call', { tool: 'Read' }, async ($, e, next) => {
    const plan = await asPlan($, e.file_path, true)
    const before = plan === null ? null : await textOf($, plan)
    if (plan !== null) await lookForOthers($, plan)
    const ran = await next(e)
    const note = plan === null || failed(ran) ? null : await markRead($, plan, before, ran)
    await showStatus($)
    return note === null ? ran : { ...ran, context: [...(ran.context ?? []), note] }
  }).catch(($, e, next) => next(e))
  // A tick made from Bash (`sed -i` on the plan file) is seen only here: five repos reported a
  // band stuck at its start count for a whole turn (2026-10-07). One read of a small file.
  // Bash time counts as host time for the step under way.
  on('tool.call', { tool: 'Bash' }, async ($, e, next) => {
    await update($, callsSinceTick, v => (v === null ? null : v + 1))
    const plan = await planFile($)
    if (plan !== null) await lookForOthers($, plan)
    const isOwn = plan !== null && writesPlan(e.command, plan)
    const t0 = await nowMs($)
    let ran: Awaited<ReturnType<typeof next>>
    if (isOwn) await update($, touching, v => v + 1)
    try {
      ran = await next(e)
      if (isOwn) await markOwn($, plan)
    } finally {
      if (isOwn) await update($, touching, v => Math.max(0, v - 1))
    }
    const t1 = await nowMs($)
    if (t0 !== null && t1 !== null) await update($, hostMs, v => v + (t1 - t0))
    const note = await refresh($)
    if ('deny' in ran || ran.isError) return ran
    const ctx: string[] = note === null ? [] : [note]
    const p = await read($, progress)
    if (note === null && p !== null && p.done < p.total) ctx.push(...(await stepNotes($, p, e.command, t1)))
    if (isGitCommit(e.command) && p !== null && p.total > 0) {
      const mark = await read($, doneAtLastCommit)
      await update($, doneAtLastCommit, () => p.done)
      if (p.done < p.total && mark !== null && mark === p.done) ctx.push(nudgeText(p))
    }
    return ctx.length === 0 ? ran : { ...ran, context: [...(ran.context ?? []), ...ctx] }
  }).catch(($, e, next) => next(e))
  // A question or plan-approval dialog waits on the owner: its time is owner wait. An old plan is not asked about (0.13.0).
  for (const tool of OWNER_TOOLS) {
    on('tool.call', { tool }, async ($, e, next) => {
      const plan = tool === 'ExitPlanMode' ? await planFile($) : null
      const text = plan === null ? null : await textOf($, plan)
      if (plan !== null) {
        const refusal = askRefusal(plan, text, await read($, hasFailed), await read($, oldText))
        await update($, oldText, () => null)
        if (refusal !== null) return { deny: refusal }
      }
      const t0 = await nowMs($)
      const ran = await next(e)
      const t1 = await nowMs($)
      if (t0 !== null && t1 !== null) await update($, waitMs, v => v + (t1 - t0))
      if (plan !== null && failed(ran)) await update($, oldText, () => text)
      return ran
    }).catch(($, e, next) => next(e))
  }

  // Claude Code's own moment for the numbers: a turn ended, or a limit moved by a point.
  on('session.measure', async ($, e, next) => {
    await learnCompact($)
    await showStatus($)
    return next(e)
  })

  on('turn.complete', async ($, e, next) => {
    await refresh($)
    const t = await nowMs($)
    await update($, idleFrom, () => t)
    return next(e)
  })

  // The time between a turn's end and the owner's next prompt is the owner's.
  on('prompt.submit', async ($, e, next) => {
    const from = await read($, idleFrom)
    const t = await nowMs($)
    // Never more than the step's own time: a turn that began without this event left the mark of the evening before, and
    // the night was taken off a step that began in the afternoon, "-47532 s into the step" (0.11.0).
    const since = await read($, nowSince)
    if (from !== null && t !== null) await update($, waitMs, v => v + Math.max(0, t - Math.max(from, since ?? from)))
    await update($, idleFrom, () => null)
    return next(e)
  })

  // One session-scoped line in the system prompt, only while a plan file with a checklist is
  // known: sessions in other repos believed the mod was "not installed here" (2026-10-07).
  // A repo behind the standard gets its own line, plan or not (0.7.0).
  on('prompt.compose', async ($, e, next) => {
    const r = await next(e)
    const sections = [...r.sections]
    const b = await read($, behind)
    if (b !== null) sections.push({ id: 'plan-progress:behind', text: b, scope: 'session' })
    if (await read($, uncapped)) sections.push({ id: 'plan-progress:uncapped', text: UNCAPPED_TEXT, scope: 'session' })
    const p = await read($, progress)
    if (p !== null && p.total > 0) {
      sections.push({ id: 'plan-progress:plan', text: composeText(p, await read($, median)), scope: 'session' })
    }
    return sections.length === r.sections.length ? r : { sections }
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const p = await read($, progress)
    if (e.props.hasSurvey || p === null || p.total === 0 || (await read($, isHidden))) {
      return next(e)
    }
    const { Box, Button, Text } = $.ui.resolve(e)
    const width = e.props.bodyColumns ?? e.viewport?.columns ?? 80
    const head = `plan ${p.done}/${p.total} ${bar(p.done, p.total)} `
    const ckpt = await read($, checkpointAt)
    const file = p.path.split('/').pop() ?? p.path
    const since = await read($, nowSince)
    const at = await nowMs($)
    const timed = p.now ? timing(p.estimate, at === null ? null : since, at ?? 0) : ''
    const left = p.waiting > 0 ? `${waitingText(p)} | ` : ''
    const saved = ckpt ? ` (ckpt ${ckpt.slice(11)})` : ''
    const tail = `${left}${p.now ? `now: ${p.now}` : 'all steps done'}${timed}${saved} [${file}]`
    const room = Math.max(8, width - head.length - 10)
    return (
      <Box>
        <Text dimColor={!e.props.isWorking}>{head}</Text>
        <Text>{tail.slice(0, room)} </Text>
        <Button key="hide" label="Hide" onPress={() => update($, isHidden, () => true)} />
      </Box>
    )
  })
}
