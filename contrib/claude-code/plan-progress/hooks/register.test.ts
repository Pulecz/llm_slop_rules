// SPDX-License-Identifier: GPL-3.0-or-later
import { expect, mock, test } from 'claude-code/testing'
import type { Engine } from 'claude-code/testing'
import type { On } from 'claude-code'

import {
  afterEdit, applyCheckpoint, askRefusal, asEntry, bar, behindText, checkpointBlock, composeText, doneWhenOf, estimateOf,
  isGitCommit, gitRead, itemsOf, medianOf, nudgeText, numbersText, openStepsOf, parse, planKey, semverLt, shortHead, stampOf,
  standardDirOf,
  namesMachine, startsMachine, stepLines, tickedBy, tickNote, tickRefusal, timing,
  writesPlan,
} from './register'

test('parse counts ticked and open steps and names the next one', async () => {
  const text = [
    '# plan',
    '- [x] skeleton',
    '- [X] types',
    '- [ ] hot reload   ',
    '- [ ] copy to repo',
    'not a step',
    '  - [x] indented done',
  ].join('\n')
  const p = parse(text)
  expect(p.total).toBe(5)
  expect(p.done).toBe(3)
  expect(p.now).toBe('hot reload')
  expect(p.estimate).toBe(null)
})

// 0.11.0, an adopter's report: a refused step stays open in its place, and later ones go on.
test('now is the step that is worked on, and a step left open behind it is named as waiting', async () => {
  const plan = (marks: string): string => [...marks].map((m, i) => `- [${m}] ${i + 1}. step (~${i + 1} min)`).join('\n')
  const at = (marks: string): [string | null, number, string | null] => {
    const p = parse(plan(marks))
    return [p.now, p.waiting, p.waitingHead]
  }
  expect(at('xxx xx  ')).toEqual(['7. step (~7 min)', 1, '4. step'])
  expect(parse(plan('xxx xx  ')).estimate).toBe(7)
  expect(at('xxx     ')).toEqual(['4. step (~4 min)', 0, null])
  expect(at('x  xx')).toEqual(['2. step (~2 min)', 1, '3. step'])
  expect(at('xxx xx >')).toEqual(['8. step (~8 min)', 2, '4. step'])
  expect(at('xxx>xx  ')).toEqual(['4. step (~4 min)', 0, null])
  expect(at('xxxx')).toEqual([null, 0, null])
  expect(parse(plan('x>  ')).total).toBe(4)
  expect(shortHead('TASK 1572: the shader for the rain on the windscreen (~25 min)')).toBe('TASK 1572: the shader for the ...')
  const said = composeText({ path: '/p.md', ...parse(plan('xxx xx  ')) })
  expect(said.includes('done 5 of 8, 1 waiting: 4. step, now: 7. step (~7 min).')).toBe(true)
  const block = checkpointBlock(plan('xxx xx  '), { date: 'A', commit: null })
  expect(block.includes('done 5 of 8; 1 waiting: 4. step; now: 7. step')).toBe(true)
})

// The times are those of the report: 2.7, 5.6 and 2.3 minutes, which 0.10.0 recorded as 11.0, 16.6 and 18.9.
test('the records of three ticks behind an open step add up to the time that passed', async ($, on) => {
  const clock = mock.clock(on, { now: 0 })
  const steps = ['1572', '1573', '1574', '1575', '1576']
  let done = ['1573']
  const kept: Record<string, unknown> = { 'plan:/proj': { path: '/plans/p.md', session: 'S1' } }
  on('store.get', async ($, e) => ({ value: kept[(e as { key: string }).key] }))
  on('store.set', async ($, e) => {
    const { key, value } = e as { key: string; value: unknown }
    kept[key] = value
    return { value: undefined }
  })
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('session.model', async () => ({ value: 'claude-test' }))
  on('fs.read', async () => ({ value: steps.map(s => `- [${done.includes(s) ? 'x' : ' '}] ${s} (~10 min)`).join('\n') }))
  on('ui.status', async () => ({ value: undefined }))
  let next: string | null = null
  on('tool.call', { tool: 'Bash' }, async () => {
    if (next !== null) done = [...done, next]
    return BASH_OK
  })
  await $.tool.call({ tool: 'Bash', command: 'ls' })
  for (const [step, minutes] of [['1574', 2.7], ['1575', 5.6], ['1576', 2.3]] as const) {
    await clock.advance(minutes * 60000)
    next = step
    const r = await $.tool.call({ tool: 'Bash', command: `sed -i 's/x/x/' /plans/p.md # ${step}` })
    expect((('context' in r ? r.context : undefined) ?? []).join(' ').includes(`took ${minutes} min of work`)).toBe(true)
  }
  const records = kept.steps as Array<{ form: number; work: number }>
  expect(records.map(r => r.form)).toEqual([2, 2, 2])
  expect(Math.round(records.reduce((a, r) => a + r.work, 0) * 10) / 10).toBe(10.6)
})

test('parse without a checklist is empty', async () => {
  const p = parse('# plan\n\nprose only\n')
  expect(p.total).toBe(0)
  expect(p.done).toBe(0)
  expect(p.now).toBe(null)
})

test('bar fills proportionally', async () => {
  const f = String.fromCharCode(0x25b0)
  const o = String.fromCharCode(0x25b1)
  expect(bar(0, 4, 4)).toBe(o.repeat(4))
  expect(bar(2, 4, 4)).toBe(f.repeat(2) + o.repeat(2))
  expect(bar(4, 4, 4)).toBe(f.repeat(4))
})

test('checkpoint block names progress, the next step and the done steps', async () => {
  const plan = ['# Plan: x', '', '## Context', 'prose', '- [x] one', '- [x] two', '- [ ] three'].join('\n')
  const block = checkpointBlock(plan, { date: '2026-10-06 14:32', commit: 'abc1234' })
  expect(block.includes('## Checkpoint (2026-10-06 14:32)')).toBe(true)
  expect(block.includes('done 2 of 3; now: three')).toBe(true)
  expect(block.includes('- last commit abc1234\n')).toBe(true)
  expect(block.includes('done steps: one; two')).toBe(true)
})

test('applyCheckpoint inserts under the title, then replaces in place', async () => {
  const plan = ['# Plan: x', '', '## Context', 'prose', '- [ ] one'].join('\n')
  const first = applyCheckpoint(plan, checkpointBlock(plan, { date: 'A', commit: null }))
  expect(first.split('\n')[2]).toBe('## Checkpoint (A)')
  expect(first.includes('## Context')).toBe(true)
  const second = applyCheckpoint(first, checkpointBlock(first, { date: 'B', commit: null }))
  expect(second.includes('## Checkpoint (A)')).toBe(false)
  expect(second.includes('## Checkpoint (B)')).toBe(true)
  expect(second.split('## Checkpoint').length).toBe(2)
  expect(second.includes('not a git work tree')).toBe(true)
})

test('planKey is one entry per project root', async () => {
  expect(planKey('/work/u/playground/claude/x')).toBe('plan:/work/u/playground/claude/x')
  expect(planKey('/a') === planKey('/b')).toBe(false)
})

test('composeText names the file, the count and the next step', async () => {
  const t = composeText({ path: '/work/u/.claude/plans/p.md', done: 2, total: 5, now: 'write tests', waiting: 0,
    waitingHead: null, estimate: 10, openEstimate: 30, openEstimated: 3 })
  expect(t.includes('reads /work/u/.claude/plans/p.md')).toBe(true)
  expect(t.includes('done 2 of 5, now: write tests')).toBe(true)
  expect(t.includes('/plan-checkpoint')).toBe(true)
  const done = composeText({ path: '/p.md', done: 3, total: 3, now: null, waiting: 0, waitingHead: null,
    estimate: null, openEstimate: 0, openEstimated: 0 })
  expect(t.includes('Estimates total')).toBe(false)
  expect(done.includes('done 3 of 3.')).toBe(true)
})

test('asEntry accepts the 0.4.0 shape and ignores a 0.3.x string', async () => {
  expect(asEntry({ path: '/p.md', session: 'S1' })).toEqual({ path: '/p.md', session: 'S1' })
  expect(asEntry('/p.md')).toBe(null)
  expect(asEntry({ path: '', session: 'S1' })).toBe(null)
})

test('isGitCommit sees commits and not other git commands', async () => {
  expect(isGitCommit('git add a && git commit -q -F - <<EOF')).toBe(true)
  expect(isGitCommit('git -C ../x commit -m y')).toBe(true)
  expect(isGitCommit('git log --oneline -3; git status')).toBe(false)
  expect(isGitCommit('echo "commit" | cat')).toBe(false)
})

test('nudgeText names the count and the file', async () => {
  const t = nudgeText({ path: '/p.md', done: 0, total: 5, now: 'x', estimate: null })
  expect(t.startsWith('plan-progress: plan 0/5 in /p.md')).toBe(true)
})

const BASH_OK = { result: { stdout: '', stderr: '', interrupted: false } }

test('a Bash call that ticks the plan file refreshes the band within the turn', async ($, on) => {
  let text = '# plan\n- [ ] one\n- [ ] two\n'
  const statuses: Array<string | undefined> = []
  mock.store(on, { 'plan:/proj': { path: '/plans/p.md', session: 'S1' } })
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('fs.read', async () => ({ value: text }))
  on('ui.status', async ($, e) => {
    statuses.push((e as { text?: string }).text)
    return { value: undefined }
  })
  on('tool.call', { tool: 'Bash' }, async () => {
    text = '# plan\n- [x] one\n- [ ] two\n'
    return BASH_OK
  })
  await $.tool.call({ tool: 'Bash', command: "sed -i 's/- \\[ \\] one/- [x] one/' /plans/p.md" })
  expect(statuses[statuses.length - 1]).toBe('plan 1/2')
})

test('a plan stored by another session is not shown', async ($, on) => {
  const statuses: Array<string | undefined> = []
  mock.store(on, { 'plan:/proj': { path: '/plans/p.md', session: 'S1' } })
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S2' }))
  on('fs.read', async () => ({ value: '# plan\n- [x] one\n- [ ] two\n' }))
  on('ui.status', async ($, e) => {
    statuses.push((e as { text?: string }).text)
    return { value: undefined }
  })
  on('tool.call', { tool: 'Bash' }, async () => BASH_OK)
  await $.tool.call({ tool: 'Bash', command: 'ls' })
  expect(statuses.length > 0).toBe(true)
  expect(statuses[statuses.length - 1]).toBe(undefined)
})

test('a second commit with no tick appends a context reminder; the first does not', async ($, on) => {
  mock.store(on, { 'plan:/proj': { path: '/plans/p.md', session: 'S1' } })
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('fs.read', async () => ({ value: '# plan\n- [ ] one\n- [ ] two\n' }))
  on('ui.status', async () => ({ value: undefined }))
  on('tool.call', { tool: 'Bash' }, async () => BASH_OK)
  const first = await $.tool.call({ tool: 'Bash', command: 'git commit -qm one' })
  expect('context' in first && first.context !== undefined).toBe(false)
  const second = await $.tool.call({ tool: 'Bash', command: 'git add x && git commit -qm two' })
  const ctx = 'context' in second ? second.context : undefined
  expect(ctx !== undefined && ctx.some(c => c.startsWith('plan-progress: plan 0/2 in /plans/p.md'))).toBe(true)
})

test('estimateOf reads (~N min) and parse carries the current step estimate', async () => {
  expect(estimateOf('3. write the check (~25 min)')).toBe(25)
  expect(estimateOf('3. write the check')).toBe(null)
  const p = parse('# plan\n- [x] 1. a (~5 min)\n- [ ] 2. b (~ 15 min)\n- [ ] 3. c\n')
  expect(p.estimate).toBe(15)
  expect(p.now).toBe('2. b (~ 15 min)')
})

test('estimateOf takes the first (~N min, with a note after it', async () => {
  expect(estimateOf('7. KB lessons (~5 min, grown scope)')).toBe(5)
  expect(estimateOf('2. build (~10 min, took 12; build wall 7.5 min)')).toBe(10)
  expect(estimateOf('2. build (~1 minute)')).toBe(null)
})

test('an estimate on a wrapped line or a sub-bullet of the step counts; after a blank line it does not', async () => {
  const text = [
    '# p',
    '- [ ] 1. oomph file: replace the name;',
    '  grep it again (~1 min).',
    '- [ ] 2. two',
    '  - a sub-bullet (~3 min)',
    '- [ ] 3. three',
    '',
    '  (~9 min) under a blank line',
    'not indented (~4 min)',
  ].join('\n')
  expect(openStepsOf(text).map(s => s.est)).toEqual([1, 3, null])
  const p = parse(text)
  expect(p.now).toBe('1. oomph file: replace the name;')
  expect(p.estimate).toBe(1)
  expect(p.total).toBe(3)
  expect(p.openEstimate).toBe(4)
  expect(p.openEstimated).toBe(2)
})

test('before the first tick the line sets the estimates against the fleet median', async () => {
  const p = { path: '/p.md', done: 0, total: 4, now: '1. a', waiting: 0, waitingHead: null, estimate: 20,
    openEstimate: 80, openEstimated: 4 }
  const t = composeText(p, 0.08)
  expect(t.includes('Estimates total 80 min over 4 of 4 steps')).toBe(true)
  expect(t.includes('the measured fleet median (0.08 of an estimate) puts the work at about 6 min')).toBe(true)
  expect(composeText(p, null).includes('the fleet calibration line could not be read')).toBe(true)
  expect(composeText({ ...p, done: 1 }, 0.08).includes('Estimates total')).toBe(false)
})

test('stamp, version order, median and the standard dir', async () => {
  expect(stampOf('# CLAUDE.md - x\n\nStandard: llm_slop_rules v1.0.0\n')).toBe('1.0.0')
  expect(stampOf('# no stamp\n')).toBe(null)
  expect(semverLt('1.0.0', '2.14.0')).toBe(true)
  expect(semverLt('2.9.0', '2.14.0')).toBe(true)
  expect(semverLt('2.14.0', '2.14.0')).toBe(false)
  expect(semverLt('2.14.1', '2.14.0')).toBe(false)
  expect(medianOf('  steps): a step takes a median 0.08 of its estimate, a step')).toBe(0.08)
  expect(medianOf('nothing here')).toBe(null)
  expect(standardDirOf('/work/u/playground/claude/x', '')).toBe('/work/u/playground/claude/llm_slop_rules')
  expect(standardDirOf('/work/u/playground/claude/x/', undefined)).toBe('/work/u/playground/claude/llm_slop_rules')
  expect(standardDirOf('/r', '/opt/std/')).toBe('/opt/std')
  expect(behindText('1.0.0', '2.14.0', '/s').includes('stamped v1.0.0 and the standard is at v2.14.0')).toBe(true)
  expect(behindText('1.0.0', '2.14.0', '/s').includes('handoff')).toBe(false)
})

test('a repo stamped behind the standard gets a system-prompt line at session start', async ($, on) => {
  const asked: string[] = []
  let cap = 'max\n'
  let owned = '/pg/llm_slop_rules'
  on('process.run', async ($, e) => {
    const argv = (e as { argv: readonly string[] }).argv
    // The folder is a word of its own to the shell, never a part of the script (0.13.2).
    if (argv[0] === 'sh' && argv.length === 5 && argv[2].includes('-prune -type d -user')) {
      return { value: { exitCode: argv[4] === owned && !argv[2].includes(owned) ? 0 : 1, stdout: '', stderr: '' } }
    }
    if (argv[0] === 'sh') return { value: { exitCode: 0, stdout: cap, stderr: '' } }
    asked.push(argv.join(' '))
    return { value: { exitCode: 0, stdout: 'standard_handoff.md\n', stderr: '' } }
  })
  on('session.root', async () => ({ value: '/pg/repo' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('fs.read', async ($, e) => {
    const path = (e as { path: string }).path
    if (path === '/pg/repo/CLAUDE.md') return { value: '# CLAUDE.md - r\n\nStandard: llm_slop_rules v1.0.0\n' }
    if (path === '/pg/llm_slop_rules/VERSION') return { value: '2.14.0\n' }
    if (path === '/pg/llm_slop_rules/templates/CLAUDE.md') {
      return { value: 'a step takes a median 0.08 of its estimate' }
    }
    throw new Error('no such file')
  })
  on('ui.status', async () => ({ value: undefined }))
  on('command.register', async () => ({ value: undefined }))
  on('session.start', async () => ({ cwd: '/pg/repo' }))
  on('prompt.compose', async () => ({ sections: [] }))
  await $.session.start({ cwd: '/pg/repo', surface: 'terminal', isInteractive: true })
  const r = await $.prompt.compose({ model: 'claude-test', promptModel: 'claude-test', surfaces: ['terminal'],
    tools: [], outputStyle: null, traits: [] })
  const ids = r.sections.map(x => x.id)
  expect(ids.includes('plan-progress:behind')).toBe(true)
  const line = r.sections.find(x => x.id === 'plan-progress:behind')
  expect(line !== undefined && line.text.includes('/pg/llm_slop_rules/README.md')).toBe(true)
  // A handoff in the root is the repo's own CLAUDE.md's to speak of: git is not asked, and the line names none (0.11.0).
  expect(asked).toEqual([])
  expect(line !== undefined && line.text.includes('handoff')).toBe(false)
  // The same session has no memory cap; the next one has (0.9.0, rule 35).
  const none = r.sections.find(x => x.id === 'plan-progress:uncapped')
  expect(none !== undefined && none.text.includes('without a memory cap')).toBe(true)
  cap = '12884901888\n'
  await $.session.start({ cwd: '/pg/repo', surface: 'terminal', isInteractive: true })
  const again = await $.prompt.compose({ model: 'claude-test', promptModel: 'claude-test', surfaces: ['terminal'],
    tools: [], outputStyle: null, traits: [] })
  expect(again.sections.some(x => x.id === 'plan-progress:uncapped')).toBe(false)
  expect(again.sections.some(x => x.id === 'plan-progress:behind')).toBe(true)
  // A folder of that name that somebody else put beside the project is not the standard (0.13.1).
  owned = 'nothing'
  await $.session.start({ cwd: '/pg/repo', surface: 'terminal', isInteractive: true })
  const foreign = await $.prompt.compose({ model: 'claude-test', promptModel: 'claude-test', surfaces: ['terminal'],
    tools: [], outputStyle: null, traits: [] })
  expect(foreign.sections.some(x => x.id === 'plan-progress:behind')).toBe(false)
})

// `git status` starts the clean filters a repo's settings name (0.11.0, auditer's review).
test('a checkpoint asks git for the last commit and for nothing else', async ($, on) => {
  mock.clock(on, { now: 0 })
  mock.store(on, { 'plan:/proj': { path: '/plans/p.md', session: 'S1' } })
  const asked: string[][] = []
  let wrote = ''
  on('process.run', async ($, e) => {
    asked.push([...(e as { argv: readonly string[] }).argv])
    return { value: { exitCode: 0, stdout: 'abc1234\n', stderr: '' } }
  })
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('fs.read', async () => ({ value: '# plan\n- [x] 1. one\n- [ ] 2. two\n' }))
  on('fs.write', async ($, e) => {
    wrote = String((e as { content?: unknown; text?: unknown }).content ?? (e as { text?: unknown }).text)
    return { value: undefined }
  })
  on('ui.status', async () => ({ value: undefined }))
  await $.command.run({ command: 'plan-checkpoint', args: '' })
  expect(asked).toEqual([gitRead('log', '-1', '--format=%h')])
  // What tools/git-read.sh switches off is off here too; the selftest holds the two lists against each other.
  const argv = gitRead('log')
  expect(argv[0]).toBe('env')
  expect(argv.indexOf('GIT_NO_LAZY_FETCH=1') < argv.indexOf('git')).toBe(true)
  expect(argv[argv.indexOf('GIT_DIR') - 1]).toBe('-u')
  expect(wrote.includes('- last commit abc1234\n')).toBe(true)
})

test('the plan-approval dialog and the drafting before it are not step 1 work', async ($, on) => {
  const clock = mock.clock(on, { now: 0 })
  let text = '# plan\n- [ ] 1. one (~10 min)\n- [ ] 2. two (~10 min)\n'
  mock.store(on, { 'plan:/proj': { path: '/plans/p.md', session: 'S1' } })
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('session.model', async () => ({ value: 'claude-test' }))
  on('fs.read', async () => ({ value: text }))
  on('ui.status', async () => ({ value: undefined }))
  on('prompt.attachment', async ($, e) => ({ text: e.text }))
  on('tool.call', { tool: 'ExitPlanMode' }, async () => {
    await clock.advance(120000)
    return { deny: 'test stub: the owner approved' }
  })
  let tick = false
  on('tool.call', { tool: 'Bash' }, async () => {
    if (tick) text = '# plan\n- [x] 1. one (~10 min)\n- [ ] 2. two (~10 min)\n'
    return BASH_OK
  })
  await $.tool.call({ tool: 'Bash', command: 'ls' })
  await clock.advance(300000)
  await $.tool.call({ tool: 'ExitPlanMode' })
  await $.prompt.attachment({ type: 'plan_mode_exit', text: 'exit', origin: { kind: 'engine' },
    detail: { planFilePath: '/plans/p.md', hasPlan: true } })
  await clock.advance(180000)
  tick = true
  const r = await $.tool.call({ tool: 'Bash', command: "sed -i 's/- \\[ \\] 1/- [x] 1/' /plans/p.md" })
  const ctx = 'context' in r ? r.context : undefined
  const note = ctx === undefined ? '' : ctx.join(' ')
  expect(note.includes('3.0 min of work against ~10 (0.30x)')).toBe(true)
})

// 0.11.0: this repo's own plan 20; its first tick was refused at "-47532 s into the step".
test('a night before the approval is not taken off the first step', async ($, on) => {
  const clock = mock.clock(on, { now: 0 })
  let text = '# plan\n- [ ] 1. one (~10 min)\n- [ ] 2. two (~10 min)\n'
  mock.store(on, { 'plan:/proj': { path: '/plans/p.md', session: 'S1' } })
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('session.model', async () => ({ value: 'claude-test' }))
  on('fs.read', async () => ({ value: text }))
  on('ui.status', async () => ({ value: undefined }))
  on('prompt.attachment', async ($, e) => ({ text: e.text }))
  on('turn.complete', async () => ({ text: '' }) as never)
  on('prompt.submit', async ($, e) => ({ text: e.text }) as never)
  let tick = false
  on('tool.call', { tool: 'Bash' }, async () => {
    if (tick) text = '# plan\n- [x] 1. one (~10 min)\n- [ ] 2. two (~10 min)\n'
    return BASH_OK
  })
  await $.tool.call({ tool: 'Bash', command: 'ls' })
  await $.turn.complete({ reason: 'answer', answer: 'done' } as never)
  await clock.advance(13 * 3600000)
  await $.prompt.attachment({ type: 'plan_mode_exit', text: 'exit', origin: { kind: 'engine' },
    detail: { planFilePath: '/plans/p.md', hasPlan: true } })
  await clock.advance(180000)
  await $.prompt.submit({ text: 'go on' } as never)
  tick = true
  const r = await $.tool.call({ tool: 'Bash', command: "sed -i 's/- \\[ \\] 1/- [x] 1/' /plans/p.md" })
  const note = (('context' in r ? r.context : undefined) ?? []).join(' ')
  expect(note.includes('3.0 min of work against ~10 (0.30x) and 0.0 min waiting on the owner')).toBe(true)
})

test('timing prints the estimate and the minutes since the step became current', async () => {
  expect(timing(20, 1000, 1000 + 7 * 60000)).toBe(' (~20 min, 7 in)')
  expect(timing(null, 1000, 1000 + 7 * 60000)).toBe(' (7 in)')
  expect(timing(20, null, 5)).toBe(' (~20 min)')
  expect(timing(null, null, 5)).toBe('')
})

test('openStepsOf lists the open steps with their estimates', async () => {
  const o = openStepsOf('# p\n- [x] 1. a (~5 min)\n- [ ] 2. b (~10 min)\n- [ ] 3. c\n')
  expect(o.length).toBe(2)
  expect(o[0].est).toBe(10)
  expect(o[1].est).toBe(null)
})

test('tickNote names work, the ratio, the owner wait and the plan ratio', async () => {
  const t = tickNote(3, 2, 10, 0.3)
  expect(t.includes('3.0 min of work against ~10 (0.30x)')).toBe(true)
  expect(t.includes('2.0 min waiting on the owner')).toBe(true)
  expect(t.includes('this plan so far 0.30x')).toBe(true)
  expect(tickNote(1, 0, null, null).includes('(no estimate on it)')).toBe(true)
})

test('a tick after a dialog counts the dialog as owner wait and the rest as work', async ($, on) => {
  const clock = mock.clock(on, { now: 0 })
  let text = '# plan\n- [ ] 1. one (~10 min)\n- [ ] 2. two (~10 min)\n'
  mock.store(on, { 'plan:/proj': { path: '/plans/p.md', session: 'S1' } })
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('session.model', async () => ({ value: 'claude-test' }))
  on('fs.read', async () => ({ value: text }))
  on('ui.status', async () => ({ value: undefined }))
  on('tool.call', { tool: 'AskUserQuestion' }, async () => {
    await clock.advance(120000)
    return { deny: 'test stub: the owner answered' }
  })
  let tick = false
  on('tool.call', { tool: 'Bash' }, async () => {
    if (tick) text = '# plan\n- [x] 1. one (~10 min)\n- [ ] 2. two (~10 min)\n'
    return BASH_OK
  })
  await $.tool.call({ tool: 'Bash', command: 'ls' })
  await $.tool.call({ tool: 'AskUserQuestion', questions: [{ question: 'q?', header: 'h', multiSelect: false,
    options: [{ label: 'a', description: 'b' }, { label: 'c', description: 'd' }] }] })
  await clock.advance(180000)
  tick = true
  const r = await $.tool.call({ tool: 'Bash', command: "sed -i 's/- \\[ \\] 1/- [x] 1/' /plans/p.md" })
  const ctx = 'context' in r ? r.context : undefined
  const note = ctx === undefined ? '' : ctx.join(' ')
  expect(note.includes('3.0 min of work against ~10 (0.30x)')).toBe(true)
  expect(note.includes('2.0 min waiting on the owner')).toBe(true)
})

test('tickedBy names the steps an edit ticks; afterEdit applies once or every time', async () => {
  const before = '# p\n- [x] 1. a\n- [ ] 2. b\n- [ ] 3. c\n'
  expect(tickedBy(before, before.replace('- [ ] 2', '- [x] 2')).map(i => i.head)).toEqual(['2. b'])
  expect(tickedBy(before, before.replace('- [ ] 2', '- [x] 2').replace('- [ ] 3', '- [x] 3')).length).toBe(2)
  expect(tickedBy(before, before.replace('- [x] 1', '- [ ] 1')).length).toBe(0)
  expect(afterEdit('a b a', 'a', 'x', false)).toBe('x b a')
  expect(afterEdit('a b a', 'a', 'x', true)).toBe('x b x')
  expect(afterEdit('a $& a', '$&', '$1', false)).toBe('a $1 a')
  expect(afterEdit('a b', 'z', 'x', false)).toBe(null)
})

test('tickRefusal names each reason and quotes the done-when; (early: why) passes', async () => {
  const one = itemsOf('- [x] 2. b (~10 min)\n  - done when: the suite is green\n')
  expect(doneWhenOf(one[0].text)).toBe('the suite is green')
  expect(tickRefusal(one, 120000, 3)).toBe(null)
  const fast = tickRefusal(one, 20000, 3) ?? ''
  expect(fast.includes('comes 20 s into the step')).toBe(true)
  expect(fast.includes('"the suite is green"')).toBe(true)
  expect((tickRefusal(one, 120000, 0) ?? '').includes('no other tool call between')).toBe(true)
  const two = itemsOf('- [x] 2. b\n- [x] 3. c\n')
  expect((tickRefusal(two, 120000, 3) ?? '').includes('ticks 2 steps in one edit')).toBe(true)
  expect(tickRefusal(itemsOf('- [x] 2. b (early: done in step 1)\n'), 1000, 0)).toBe(null)
  expect(tickRefusal(itemsOf('- [x] 2. b (early: )\n'), 1000, 0) === null).toBe(false)
  expect(tickRefusal([], 0, 0)).toBe(null)
})

const EDIT_OK = (old: string, neu: string) => ({
  result: { filePath: '/plans/p.md', oldString: old, newString: neu, originalFile: null, structuredPatch: [],
    userModified: false, replaceAll: false },
})

test('an Edit that ticks unearned is refused before it runs; an earned one passes', async ($, on) => {
  const clock = mock.clock(on, { now: 0 })
  let text = '# plan\n- [ ] 1. one (~10 min)\n- [ ] 2. two (~10 min)\n- [ ] 3. three (~10 min)\n'
  let edits = 0
  mock.store(on, { 'plan:/proj': { path: '/plans/p.md', session: 'S1' } })
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('session.model', async () => ({ value: 'claude-test' }))
  on('fs.read', async () => ({ value: text }))
  on('ui.status', async () => ({ value: undefined }))
  on('tool.call', { tool: 'Bash' }, async () => BASH_OK)
  on('tool.call', { tool: 'Edit' }, async ($, e) => {
    const ed = e as { old_string: string; new_string: string }
    text = text.replace(ed.old_string, () => ed.new_string)
    edits++
    return EDIT_OK(ed.old_string, ed.new_string)
  })
  const tick = (n: string) => $.tool.call({ tool: 'Edit', file_path: '/plans/p.md', old_string: `- [ ] ${n}.`,
    new_string: `- [x] ${n}.` })
  await $.tool.call({ tool: 'Bash', command: 'ls' })
  await clock.advance(20000)
  const early = await tick('1')
  expect('deny' in early && early.deny.includes('comes 20 s into the step')).toBe(true)
  expect(edits).toBe(0)
  await clock.advance(60000)
  const ok = await tick('1')
  expect('deny' in ok).toBe(false)
  expect(edits).toBe(1)
  await clock.advance(120000)
  const again = await tick('2')
  expect('deny' in again && again.deny.includes('no other tool call between')).toBe(true)
  await $.tool.call({ tool: 'Bash', command: 'make check' })
  const both = await $.tool.call({ tool: 'Edit', file_path: '/plans/p.md',
    old_string: '- [ ] 2. two (~10 min)\n- [ ] 3.', new_string: '- [x] 2. two (~10 min)\n- [x] 3.' })
  expect('deny' in both && both.deny.includes('ticks 2 steps in one edit')).toBe(true)
  const reasoned = await $.tool.call({ tool: 'Edit', file_path: '/plans/p.md', old_string: '- [ ] 2. two (~10 min)',
    new_string: '- [x] 2. two (~10 min) (early: its work went in with step 1)' })
  expect('deny' in reasoned).toBe(false)
  expect(edits).toBe(2)
  const other = await $.tool.call({ tool: 'Edit', file_path: '/proj/README.md', old_string: 'a', new_string: 'b' })
  expect('deny' in other).toBe(false)
})

// 0.12.0: a session's own check took 50 minutes in a container that no step named.
test('startsMachine knows what starts one, and namesMachine the step that asks for it', async () => {
  for (const c of [
    'podman run --rm arch', 'podman pull docker.io/archlinux', 'cd x && docker build -t y .', 'docker compose up -d',
    'podman --root /x run a', 'distrobox create -i arch', 'distrobox-enter a', 'qemu-system-x86_64 -m 2G',
    'nice podman build .', 'sudo systemd-nspawn -D /x', 'virsh start win',
  ]) expect([c, startsMachine(c)]).toEqual([c, true])
  for (const c of ['podman ps', 'podman images', 'docker system df', 'grep -n podman README.md', 'cat docker-run.md',
    'git commit -m "podman run"', 'make test', 'podman unshare du -s x']) expect([c, startsMachine(c)]).toEqual([c, false])
  expect(namesMachine('4. the rpm, built in a container (~8 min)')).toBe(true)
  expect(namesMachine('try it in two VMs')).toBe(true)
  expect(namesMachine('4. the images of the shop (~8 min)')).toBe(false)
})

test('stepLines says each thing once for a step, and a step without an estimate every ten minutes', async () => {
  const min = 60000
  const at = { now: '1. a (~5 min)', estimate: 5 }
  const first = stepLines(at, 9 * min, false, null)
  expect(first.lines).toEqual([])
  const twice = stepLines(at, 10 * min, false, first.said)
  expect(twice.lines.length).toBe(1)
  expect(twice.lines[0].includes('10 min of work on this step, estimated ~5.')).toBe(true)
  expect(stepLines(at, 30 * min, false, twice.said).lines).toEqual([])
  expect(stepLines({ now: '2. b (~5 min)', estimate: 5 }, 11 * min, false, twice.said).lines.length).toBe(1)
  const bare = { now: '3. c', estimate: null }
  let said = stepLines(bare, 9 * min, false, null).said
  const heard: number[] = []
  for (let m = 9; m < 32; m++) {
    const r = stepLines(bare, m * min, false, said)
    said = r.said
    if (r.lines.length > 0) heard.push(m)
  }
  expect(heard).toEqual([10, 20, 30])
  const box = stepLines(at, min, true, null)
  expect(box.lines.length === 1 && box.lines[0].includes('no step of the plan names it')).toBe(true)
  expect(stepLines(at, min, true, box.said).lines).toEqual([])
})

test('a command that starts a container is named once, unless a step speaks of one', async ($, on) => {
  const clock = mock.clock(on, { now: 0 })
  let plan = '# plan\n- [ ] 1. the guide, read once (~5 min)\n- [ ] 2. two (~5 min)\n'
  on('store.get', async () => ({ value: { path: '/plans/p.md', session: 'S1' } }))
  on('store.set', async () => ({ value: undefined }))
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('fs.read', async () => ({ value: plan }))
  on('ui.status', async () => ({ value: undefined }))
  on('tool.call', { tool: 'Bash' }, async () => {
    await clock.advance(4 * 60000)
    return BASH_OK
  })
  const lines = async (command: string): Promise<string[]> => {
    const r = await $.tool.call({ tool: 'Bash', command })
    return 'deny' in r ? ['denied'] : (r.context ?? []).map(String)
  }
  expect(await lines('ls')).toEqual([])
  expect((await lines('podman pull archlinux')).length).toBe(1)
  expect(await lines('podman run archlinux true')).toEqual([])
  const late = await lines('ls')
  expect(late.length === 1 && late[0].includes('estimated ~5')).toBe(true)
  plan = plan.replace('read once', 'typed in a container')
  await $.tool.call({ tool: 'Bash', command: 'true' })
  expect((await lines('podman run archlinux true')).filter(l => l.includes('no step'))).toEqual([])
})

const PLAN = '/plans/p.md'
const STEPS = '# plan\n- [ ] 1. one (~5 min)\n- [ ] 2. two (~5 min)\n'
const DONE = STEPS.replaceAll('[ ]', '[x]')
const STALE = '<tool_use_error>File has been modified since read, either by the user or by a linter.</tool_use_error>'

// 0.13.0. A disk with one plan, and Claude Code's own rule for it: a Write fails while the file is not what the session last
// read or wrote. `run` is what a shell command does to the disk; `calls` lists what reached the tools.
const desk = (on: On, disk: { text: string }) => {
  const state = { known: disk.text as string | null, calls: [] as string[], answer: 'yes', status: '' as string | undefined,
    // What somebody else does right behind a call of that kind.
    behind: {} as Record<string, (() => void) | undefined>,
    // The lines Claude Code gives of a file at once; 0 for an answer without text, "unchanged since the last read".
    page: 1000,
    // Other ways to write the plan's path.
    spelled: [PLAN] }
  const lines = (text: string): string[] => text.replace(/\n$/, '').split('\n')
  const behind = (call: string): void => {
    const does = state.behind[call]
    state.behind[call] = undefined
    state.calls.push(call)
    if (does !== undefined) does()
  }
  let run: (() => void) | null = null
  const kept: Record<string, unknown> = { 'plan:/proj': { path: PLAN, session: 'S1' } }
  mock.clock(on, { now: 0 })
  on('store.get', async ($, e) => ({ value: kept[(e as { key: string }).key] }))
  on('store.set', async ($, e) => {
    const { key, value } = e as { key: string; value: unknown }
    kept[key] = value
    return { value: undefined }
  })
  on('session.root', async () => ({ value: '/proj' }))
  on('session.id', async () => ({ value: 'S1' }))
  on('session.model', async () => ({ value: 'claude-test' }))
  on('fs.read', async () => ({ value: disk.text }))
  on('ui.status', async ($, e) => {
    state.status = (e as { text?: string }).text
    return { value: undefined }
  })
  on('prompt.attachment', async ($, e) => ({ text: e.text }))
  on('tool.call', { tool: 'Bash' }, async () => {
    if (run !== null) run()
    return BASH_OK
  })
  on('tool.call', { tool: 'Read' }, async ($, e) => {
    const { offset = 1, limit = state.page } = e as { offset?: number; limit?: number }
    const all = lines(disk.text)
    const part = all.slice(offset - 1, offset - 1 + Math.min(limit, state.page))
    state.known = disk.text
    behind('Read')
    if (state.page === 0) return { result: { type: 'file_unchanged', file: { filePath: PLAN } } } as never
    return { result: { type: 'text', file: { filePath: PLAN, content: part.join('\n'), numLines: part.length, startLine: offset,
      totalLines: all.length } } }
  })
  on('process.run', async ($, e) => {
    const [name, path, how] = (e as { argv: string[] }).argv
    const isSame = name === 'test' && how === '-ef' && state.spelled.includes(path)
    return { value: { exitCode: isSame ? 0 : 1, stdout: '', stderr: '' } } as never
  })
  // Claude Code lets an Edit through while the file is newer than what the session read, and knows the whole file then.
  on('tool.call', { tool: 'Edit' }, async ($, e) => {
    const { old_string: old, new_string: neu } = e as { old_string: string; new_string: string }
    disk.text = state.known = disk.text.replace(old, neu)
    behind('Edit')
    return { result: { filePath: PLAN, oldString: old, newString: neu, originalFile: null, structuredPatch: [] } } as never
  })
  on('tool.call', { tool: 'Write' }, async ($, e) => {
    if (!state.spelled.includes((e as { file_path: string }).file_path)) {
      behind('Write elsewhere failed')
      return { result: STALE, isError: true, text: STALE } as never
    }
    if (state.known !== disk.text) {
      behind('Write failed')
      return { result: STALE, isError: true, text: STALE } as never
    }
    disk.text = state.known = (e as { content: string }).content
    behind('Write')
    return { result: { type: 'update', filePath: PLAN, content: disk.text, structuredPatch: [], originalFile: null } } as never
  })
  on('tool.call', { tool: 'ExitPlanMode' }, async () => {
    state.calls.push('asked')
    return state.answer === 'yes' ? { result: { plan: disk.text, isAgent: false } } as never : { deny: state.answer }
  })
  const write = ($: Engine, content: string) => $.tool.call({ tool: 'Write', file_path: PLAN, content })
  const shell = async ($: Engine, command: string, does: (() => void) | null = null) => {
    run = does
    await $.tool.call({ tool: 'Bash', command })
    run = null
  }
  const planning = ($: Engine, type: 'plan_mode' | 'plan_mode_reentry' | 'plan_mode_exit') =>
    $.prompt.attachment({ type, text: type, origin: { kind: 'engine' }, detail: { planFilePath: PLAN } } as never)
  // What the model reads when the owner is not asked, or '' when they are.
  const ask = async ($: Engine): Promise<string> => {
    const ran = await $.tool.call({ tool: 'ExitPlanMode' } as never)
    return ran.deny !== undefined && ran.deny.startsWith('plan-progress:') ? ran.deny : ''
  }
  return { state, kept, write, shell, planning, ask }
}

test('a plan the session ticked from the shell is written the first time', async ($, on) => {
  const disk = { text: STEPS }
  const d = desk(on, disk)
  await d.write($, STEPS)
  await d.shell($, `sed -i 's/x/y/' ${PLAN}`, () => { disk.text = DONE })
  const ran = await d.write($, '# new plan\n')
  expect(ran.isError === true || ran.deny !== undefined).toBe(false)
  expect(disk.text).toBe('# new plan\n')
  expect(d.state.calls).toEqual(['Write', 'Write failed', 'Read', 'Write'])
})

test('words that somebody else put into the plan are never written over', async ($, on) => {
  const disk = { text: STEPS }
  const d = desk(on, disk)
  const mine = `${STEPS}the owner's own words\n`
  const edit = async (old: string, neu: string): Promise<void> => {
    await $.tool.call({ tool: 'Edit', file_path: PLAN, old_string: old, new_string: neu, replace_all: false })
  }
  // Changed between two calls, during a command that does not name the plan, and before one that does. Then the ways of 0.13.1:
  // before an Edit of the session and right behind one, during a command that only reads the plan, and with a part of it read.
  const ways: Array<() => Promise<void>> = [
    async () => { disk.text = mine },
    async () => { await d.shell($, 'make test', () => { disk.text = mine }) },
    async () => {
      disk.text = mine
      await d.shell($, `sed -i 's/x/y/' ${PLAN}`, () => { disk.text = `${mine}ticked\n` })
    },
    async () => {
      disk.text = mine
      await edit('2. two', '2. two, and more')
      await d.shell($, `sed -i 's/x/y/' ${PLAN}`, () => { disk.text += 'ticked\n' })
    },
    async () => {
      d.state.behind.Edit = () => { disk.text += "the owner's own words\n" }
      await edit('2. two', '2. two, and more')
    },
    async () => { await d.shell($, `grep -c one ${PLAN}`, () => { disk.text = mine }) },
    async () => {
      disk.text = mine
      await $.tool.call({ tool: 'Read', file_path: PLAN, offset: 1, limit: 1 })
    },
  ]
  for (const way of ways) {
    d.state.known = disk.text
    await d.write($, STEPS)
    await way()
    d.state.calls = []
    expect(((await d.write($, '# new plan\n')).deny ?? '').includes('Somebody else changed it since you read it')).toBe(true)
    expect(disk.text.includes("the owner's own words\n")).toBe(true)
    expect(d.state.calls).toEqual([])
    // Once the session has read them, the plan is its own again.
    await $.tool.call({ tool: 'Read', file_path: PLAN })
    await d.shell($, `sed -i 's/x/y/' ${PLAN}`, () => { disk.text = DONE })
    await d.write($, '# new plan\n')
    expect(disk.text).toBe('# new plan\n')
  }
})

// 0.13.1. The second try stands on what the disk holds then: words from right behind the first one, or behind the mod's Read.
test('words that come between the first try and the second are never written over', async ($, on) => {
  const disk = { text: STEPS }
  const d = desk(on, disk)
  for (const call of ['Write failed', 'Read']) {
    await $.tool.call({ tool: 'Read', file_path: PLAN })
    await d.write($, STEPS)
    await d.shell($, `sed -i 's/x/y/' ${PLAN}`, () => { disk.text = DONE })
    d.state.behind[call] = () => { disk.text = `${DONE}the owner's own words\n` }
    d.state.calls = []
    const ran = await d.write($, '# new plan\n')
    expect(ran.isError === true || ran.deny !== undefined).toBe(true)
    // The session is told again, although Claude Code counts the mod's Read as the session's.
    expect((await d.write($, '# new plan\n')).deny !== undefined).toBe(true)
    expect(disk.text).toBe(`${DONE}the owner's own words\n`)
    expect(d.state.calls).toEqual(call === 'Read' ? ['Write failed', 'Read'] : ['Write failed'])
    expect(await d.ask($)).toContain('The last write of /plans/p.md failed')
  }
})

// 0.13.2, auditer's review: what came back counts, not what was asked for.
test('a page of the plan is not the plan, and all its pages are', async ($, on) => {
  const disk = { text: STEPS }
  const d = desk(on, disk)
  const mine = `${STEPS}one\ntwo\nthe owner's own words\n`
  const see = async (more: { offset?: number; limit?: number } = {}): Promise<string> =>
    ((await $.tool.call({ tool: 'Read', file_path: PLAN, ...more })).context ?? []).join(' ')
  const isRefused = async (): Promise<boolean> => (await d.write($, '# new plan\n')).deny !== undefined
  const begin = async (): Promise<void> => {
    d.state.page = 1000
    await see()
    await d.write($, STEPS)
    disk.text = mine
  }
  // A long file: its first page, a gap, then the rest in order.
  await begin()
  d.state.page = 2
  expect(await see()).toContain('offset 3 and a limit')
  expect(await isRefused()).toBe(true)
  expect(await see({ offset: 5 })).toContain('offset 3 and a limit')
  expect(await see({ offset: 3 })).toContain('offset 5 and a limit')
  expect(await isRefused()).toBe(true)
  expect(await see({ offset: 5 })).toBe('')
  expect(await isRefused()).toBe(false)
  // Pages of two texts are no whole.
  await begin()
  d.state.page = 3
  await see()
  disk.text = `another line\n${mine}`
  expect(await see({ offset: 4 })).toContain('offset 1 and a limit')
  expect(await isRefused()).toBe(true)
  // An answer without text shows nothing, and says how to get at it.
  await begin()
  d.state.page = 0
  expect(await see()).toContain('offset 1 and a limit')
  expect(await isRefused()).toBe(true)
  // The whole asked for by a limit is the whole.
  await begin()
  expect(await see({ offset: 1, limit: 500 })).toBe('')
  expect(await isRefused()).toBe(false)
  // Words that come while the Read runs: it gave the text from before them.
  await begin()
  d.state.behind.Read = () => { disk.text += 'and some more of them\n' }
  await see()
  expect(await isRefused()).toBe(true)
  expect(disk.text).toBe(`${mine}and some more of them\n`)
})

test('the plan under another spelling of its path is the plan', async ($, on) => {
  const disk = { text: STEPS }
  const d = desk(on, disk)
  const other = '/link/to/p.md'
  d.state.spelled.push(other)
  await d.write($, STEPS)
  disk.text = `${STEPS}the owner's own words\n`
  const ran = await $.tool.call({ tool: 'Write', file_path: other, content: '# new plan\n' })
  expect((ran.deny ?? '').includes('Somebody else changed it')).toBe(true)
  await $.tool.call({ tool: 'Read', file_path: other })
  await $.tool.call({ tool: 'Write', file_path: other, content: '# new plan\n' })
  expect(disk.text).toBe('# new plan\n')
})

test('a link to the plan has the guard of the plan, whatever its name is', async ($, on) => {
  const disk = { text: STEPS }
  const d = desk(on, disk)
  const other = '/link/to/notes.txt'
  d.state.spelled.push(other)
  await d.write($, STEPS)
  disk.text = `${STEPS}the owner's own words\n`
  const ran = await $.tool.call({ tool: 'Write', file_path: other, content: '# new plan\n' })
  expect((ran.deny ?? '').includes('Somebody else changed it')).toBe(true)
  expect(disk.text.includes('the owner')).toBe(true)
})

test('another file with the name of the plan is not the plan', async ($, on) => {
  const disk = { text: STEPS }
  const d = desk(on, disk)
  await d.write($, STEPS)
  d.state.calls = []
  const ran = await $.tool.call({ tool: 'Write', file_path: '/proj/docs/p.md', content: 'x' })
  expect(ran.isError).toBe(true)
  expect(d.state.calls).toEqual(['Write elsewhere failed'])
  expect(await d.ask($)).toBe('')
})

test('writesPlan: a command that only reads the plan changes nothing in it', async () => {
  const reads = ['cat /plans/p.md', 'grep -n "a|b > c" /plans/p.md | head -3', 'sed -n 1,5p /plans/p.md 2>/dev/null',
    'cd /plans && wc -l p.md 2>&1', 'N=1 awk \'{ print }\' p.md > /tmp/x; echo ok', 'if grep -q x p.md; then echo yes; fi',
    'for f in p.md; do head -1 $f; done', 'make test']
  const writes = ["sed -i 's/a/b/' /plans/p.md", 'sed -Ei s/a/b/ p.md', 'python tick.py /plans/p.md', 'cat x > /plans/p.md',
    'cat x >> "/plans/p.md"', 'cp x p.md', 'grep x p.md | tee p.md', 'cat p.md > "$X"', 'perl -pi -e s/a/b/ p.md',
    'grep -q x p.md && sh tick.sh']
  expect(reads.filter(command => writesPlan(command, PLAN))).toEqual([])
  expect(writes.filter(command => !writesPlan(command, PLAN))).toEqual([])
})

// Both letters of 2026-12-30: a finished plan, a Write that failed and the approval in one message, and the owner said yes.
test('the approval of an old plan is not asked for, and the text names the way out', async ($, on) => {
  const disk = { text: DONE }
  const d = desk(on, disk)
  await d.planning($, 'plan_mode_reentry')
  disk.text = `${DONE}\n`
  expect((await d.write($, STEPS)).isError).toBe(true)
  const failedText = await d.ask($)
  expect(failedText.includes('The last write of /plans/p.md failed') && failedText.includes('in a later message')).toBe(true)
  await $.tool.call({ tool: 'Read', file_path: PLAN })
  expect((await d.ask($)).includes('The last write')).toBe(true)
  await d.write($, STEPS)
  expect(await d.ask($)).toBe('')
  await d.planning($, 'plan_mode_exit')
  await d.shell($, `sed -i 's/x/y/' ${PLAN}`, () => { disk.text = DONE })
  await d.planning($, 'plan_mode')
  expect((await d.ask($)).includes('All 2 steps in /plans/p.md are done')).toBe(true)
  expect((await d.ask($)).includes('All 2 steps')).toBe(true)
  await d.write($, '# a plan without steps\n')
  expect(await d.ask($)).toBe('')
  expect(d.state.calls.filter(c => c === 'asked').length).toBe(2)
})

test('a plan unchanged since planning began, or since the owner said no, is refused once', async ($, on) => {
  const disk = { text: STEPS }
  const d = desk(on, disk)
  await d.planning($, 'plan_mode')
  expect((await d.ask($)).includes('what it was before this planning began')).toBe(true)
  d.state.answer = 'read the feedback first'
  expect(await d.ask($)).toBe('')
  expect((await d.ask($)).includes('what the owner said no to')).toBe(true)
  await d.write($, `${STEPS}- [ ] 3. three (~5 min)\n`)
  // The notice comes again while planning goes on, and is no new beginning.
  await d.planning($, 'plan_mode')
  d.state.answer = 'yes'
  expect(await d.ask($)).toBe('')
  expect(askRefusal(PLAN, null, false, null)).toBe(null)
})

test('the numbers under the prompt: what Claude Code says, and nothing it does not say', async () => {
  const limits = [['seven_day', 30.4], ['five_hour', 12], ['spend_limit', 1]]
    .map(([kind, percentUsed]) => ({ kind: String(kind), percentUsed: Number(percentUsed) }))
  const context = { tokens: 235400, window: 1000000 }
  expect(numbersText({ context, rateLimits: limits }, 372689)).toBe('235k, 37% until auto-compact | 5h 12% | 7d 30%')
  expect(numbersText({ context: { ...context, tokens: 380000 }, rateLimits: [] }, 372689)).toBe('380k, 0% until auto-compact')
  expect(numbersText({ context, rateLimits: [] }, 0)).toBe('235k of 1M')
  expect(numbersText({ context: { tokens: 950, window: 200000 }, rateLimits: [] }, null)).toBe('950 of 200k')
  expect(numbersText({ context: { tokens: 999600, window: 1250000 }, rateLimits: [] }, null)).toBe('1M of 1.3M')
  expect(numbersText({ context: { window: 200000 }, rateLimits: [] }, 100)).toBe('')
})

test('the numbers follow every call, with a plan and without; the word numbers turns them off for good', async ($, on) => {
  const disk = { text: STEPS }
  const d = desk(on, disk)
  let tokens = 100000
  let asked = 0
  on('session.usage', async ($, e) => {
    const isFull = (e as { breakdown?: string }).breakdown !== undefined
    if (isFull) asked++
    const breakdown = isFull ? { isAutoCompactEnabled: true, autoCompactThreshold: 200000 } : undefined
    return { value: { startedAt: 0, rateLimits: [], context: { tokens, window: 1000000, breakdown } } } as never
  })
  on('session.measure', async ($, e) => ({ changed: e.changed }))
  await d.shell($, 'ls')
  expect(d.state.status).toBe('plan 0/2 | 100k, 50% until auto-compact')
  tokens = 150000
  await $.tool.call({ tool: 'Read', file_path: '/proj/README.md' })
  expect(d.state.status).toBe('plan 0/2 | 150k, 25% until auto-compact')
  // The point is worked out from the whole conversation: asked for once, and then at the end of a turn.
  expect(asked).toBe(1)
  await $.session.measure({ context: { tokens, window: 1000000 }, rateLimits: [], changed: ['context'] } as never)
  expect(asked).toBe(2)
  const said = await $.command.run({ command: 'plan-progress', args: ' numbers ' } as never)
  expect((said as { text: string }).text.includes('hidden, in new sessions too')).toBe(true)
  expect(d.state.status).toBe('plan 0/2')
  expect(d.kept.numbers).toBe('off')
  disk.text = '# no steps\n'
  await d.shell($, 'ls')
  expect(d.state.status).toBe(undefined)
  await $.command.run({ command: 'plan-progress', args: 'numbers' } as never)
  expect(d.state.status).toBe('150k, 25% until auto-compact')
})
