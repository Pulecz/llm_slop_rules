#!/usr/bin/env python
# SPDX-License-Identifier: GPL-3.0-or-later
"""plan_timing.py - rule 26 measured: plan-step estimates against what the steps took.

Reads Claude Code transcripts (`~/.claude/projects/*/*.jsonl`, subagent transcripts left out)
modified since --since. For every approved plan (an ExitPlanMode result carrying the plan) it
takes the `- [ ] step (~N min)` lines, finds the ticks (an Edit of the plan file turning
`- [ ]` into `- [x]`, or a Bash `sed` on it), and splits each interval between ticks into:
model generation (gaps ending at an assistant record, by model), tool time by tool (gaps
ending at a tool result; Bash = host commands), and owner wait (gaps ending at a human prompt,
and AskUserQuestion / ExitPlanMode calls). Several steps ticked by one call form one unit.

Output is aggregate only: model names, task kinds and numbers; no step text, path, project
name or session id (the data is the owner's). Usage:
    python -I tools/research/plan_timing.py [--since 2026-10-12] [--root ~/.claude/projects]
    python -I tools/research/plan_timing.py --from-mod   (the plan-progress mod's own records,
        measured as the steps ran: work, owner wait and host time per tick, 0.11.0 on)
Each file's result is cached in ~/.cache/llm_slop_rules/plan_timing.json (--cache) while the
file is unchanged; --no-cache is a cold run. The output is the same either way.
"""
import argparse
import datetime as dt
import glob
import hashlib
import json
import os
import re
import statistics
import sys
import tempfile

BOX = re.compile(r'^\s*- \[([ xX>])\]\s+(.+?)\s*$')  # `>`: open, the step that is worked on (the mod's 0.11.0)
EST = re.compile(r'\(~\s*(\d+)\s*min\)')
STEP_ID = re.compile(r'^[*`\s]*([0-9]+[a-z]?)[.)]')
SAVED = re.compile(r'saved to: (\S+\.md)')
SED_BOX = re.compile(r'\\\[ \\\] (\\\(\[(\d+)-(\d+)\]\\\)|([0-9]+[a-z]?))')
MAX_STEPS = 1000
OWNER_TOOLS = {'AskUserQuestion', 'ExitPlanMode'}
KIND = {'Bash': 'host', 'Read': 'read', 'Grep': 'read', 'Glob': 'read', 'LSP': 'read',
        'Edit': 'edit', 'Write': 'edit', 'NotebookEdit': 'edit', 'WebFetch': 'web',
        'WebSearch': 'web', 'Agent': 'agent', 'Task': 'agent'}


def ts(s):
    return dt.datetime.fromisoformat(s.replace('Z', '+00:00')).timestamp()


def text_of(content):
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        return '\n'.join(text_of(b.get('content', b.get('text', ''))) if isinstance(b, dict) else str(b)
                         for b in content)
    return ''


def steps_of(plan_text):
    """Open steps of an approved plan: id, label key, estimate in minutes or None."""
    out = []
    for line in plan_text.split('\n'):
        m = BOX.match(line)
        if not m or m.group(1) not in ' >':
            continue
        label = m.group(2)
        sid = STEP_ID.match(label)
        e = EST.search(label)
        out.append({'id': sid.group(1) if sid else None, 'key': re.sub(r'\W+', '', label)[:40],
                    'est': int(e.group(1)) if e else None})
    return out


def ticked_by_edit(old, new):
    """Step ids or label keys turned from [ ] into [x] by one Edit."""
    before = {}
    for line in old.split('\n'):
        m = BOX.match(line)
        if m and m.group(1) in ' >':
            before[re.sub(r'\W+', '', m.group(2))[:40]] = m.group(2)
    hits = []
    for line in new.split('\n'):
        m = BOX.match(line)
        if m and m.group(1) in 'xX':
            key = re.sub(r'\W+', '', m.group(2))[:40]
            sid = STEP_ID.match(m.group(2))
            if key in before or sid:
                hits.append((sid.group(1) if sid else None, key))
    return hits


def ticked_by_sed(cmd):
    hits = []
    for m in SED_BOX.finditer(cmd):
        if len(hits) > MAX_STEPS:
            break
        if m.group(2):
            first, last = int(m.group(2)[:6]), int(m.group(3)[:6])
            # No plan has a thousand steps; `[1-9999999999]` in a transcript would fill the memory.
            hits += [(str(i), None) for i in range(first, min(last, first + MAX_STEPS) + 1)]
        else:
            hits.append((m.group(4), None))
    return hits


def records(path):
    for line in open(path, errors='replace'):
        try:
            d = json.loads(line)
        except ValueError:
            continue
        if d.get('timestamp') and d.get('type') in ('user', 'assistant', 'system'):
            yield d


def analyse(path, units):
    recs = list(records(path))
    tool_name = {}
    for d in recs:
        c = (d.get('message') or {}).get('content')
        if d['type'] == 'assistant' and isinstance(c, list):
            for b in c:
                if isinstance(b, dict) and b.get('type') == 'tool_use':
                    tool_name[b.get('id')] = (b.get('name'), b.get('input') or {})
    plans = []          # (approval index, plan path, steps)
    for i, d in enumerate(recs):
        c = (d.get('message') or {}).get('content')
        if d['type'] != 'user' or not isinstance(c, list):
            continue
        for b in c:
            if not (isinstance(b, dict) and b.get('type') == 'tool_result'):
                continue
            name = tool_name.get(b.get('tool_use_id'), (None, {}))[0]
            body = text_of(b.get('content'))
            if name == 'ExitPlanMode' and 'User has approved your plan' in body and '## Approved Plan:' in body:
                # A resumed or compacted session copies its history into a new transcript
                # file: one approval is counted once, by its tool-call id.
                checked.append(b.get('tool_use_id'))
                if b.get('tool_use_id') in seen:
                    continue
                seen.add(b.get('tool_use_id'))
                p = SAVED.search(body)
                steps = steps_of(body.split('## Approved Plan:', 1)[1])
                if p and steps:
                    plans.append((i, p.group(1), steps))
    for n, (start_i, plan_path, steps) in enumerate(plans):
        end_i = plans[n + 1][0] if n + 1 < len(plans) else len(recs)
        by_id = {s['id']: s for s in steps if s['id']}
        by_key = {s['key']: s for s in steps}
        ticks = []      # (record index, [steps])
        for i in range(start_i + 1, end_i):
            d = recs[i]
            c = (d.get('message') or {}).get('content')
            if d['type'] != 'assistant' or not isinstance(c, list):
                continue
            for b in c:
                if not (isinstance(b, dict) and b.get('type') == 'tool_use'):
                    continue
                inp = b.get('input') or {}
                hits = []
                if b.get('name') == 'Edit' and inp.get('file_path') == plan_path:
                    hits = ticked_by_edit(inp.get('old_string', ''), inp.get('new_string', ''))
                elif b.get('name') == 'Bash' and os.path.basename(plan_path) in (inp.get('command') or ''):
                    hits = ticked_by_sed(inp.get('command') or '')
                done = []
                for sid, key in hits:
                    s = by_id.get(sid) if sid else by_key.get(key)
                    if s and not s.get('ticked'):
                        s['ticked'] = True
                        done.append(s)
                if done:
                    checked.append(b.get('id'))
                if done and b.get('id') not in seen:
                    seen.add(b.get('id'))
                    ticks.append((i, done))
        prev = start_i
        for i, done in ticks:
            u = split(recs, prev, i, tool_name, done)
            u['day'] = recs[i]['timestamp'][:10]
            u['project'] = os.path.dirname(path)
            units.append(u)
            prev = i
        for s in steps:
            units_meta['steps'] += 1
            units_meta['with_est'] += s['est'] is not None
            units_meta['ticked'] += bool(s.get('ticked'))
    units_meta['plans'] += len(plans)
    if plans:
        units_meta['sessions'] += 1
        units_meta['projects'].add(os.path.dirname(path))


def split(recs, a, b, tool_name, done):
    cat = {}
    models = {}
    for j in range(a + 1, b + 1):
        d, p = recs[j], recs[j - 1]
        gap = max(0.0, ts(d['timestamp']) - ts(p['timestamp']))
        c = (d.get('message') or {}).get('content')
        if d['type'] == 'assistant':
            k = 'gen'
            m = (d.get('message') or {}).get('model') or '?'
            models[m] = models.get(m, 0) + gap
        elif d['type'] == 'user' and isinstance(c, list) and any(
                isinstance(x, dict) and x.get('type') == 'tool_result' for x in c):
            tid = next(x.get('tool_use_id') for x in c if isinstance(x, dict) and x.get('type') == 'tool_result')
            name = tool_name.get(tid, ('?', {}))[0] or '?'
            k = 'owner' if name in OWNER_TOOLS else KIND.get(name, 'other_tool')
        elif d['type'] == 'user' and not d.get('isMeta'):
            k = 'owner'
        else:
            k = 'other'
        cat[k] = cat.get(k, 0) + gap
    work = {k: v for k, v in cat.items() if k not in ('owner', 'other')}
    kind = max(work, key=work.get) if work else 'none'
    kind = 'llm' if kind == 'gen' else kind
    est = [s['est'] for s in done]
    return {'n': len(done), 'est': sum(est) if all(e is not None for e in est) else None,
            'work': sum(work.values()) / 60, 'owner': cat.get('owner', 0) / 60,
            'wall': sum(cat.values()) / 60, 'model': max(models, key=models.get) if models else '?',
            'kind': kind, 'host': cat.get('host', 0) / 60, 'gen': cat.get('gen', 0) / 60}


def q(xs, p):
    xs = sorted(xs)
    if not xs:
        return float('nan')
    k = (len(xs) - 1) * p
    lo, hi = int(k), min(int(k) + 1, len(xs) - 1)
    return xs[lo] + (xs[hi] - xs[lo]) * (k - lo)


def table(title, groups):
    print(f'\n{title}')
    print(f'{"group":24} {"units":>5} {"est":>5} {"med est":>7} {"med work":>8} {"work/est":>8} '
          f'{"p20":>5} {"p80":>6} {"<=est":>5} {"med wait":>8} {"host%":>5}')
    for g in sorted(groups, key=lambda g: -len(groups[g])):
        us = groups[g]
        e = [u for u in us if u['est']]
        r = [u['work'] / u['est'] for u in e]
        host = sum(u['host'] for u in us) / max(1e-9, sum(u['work'] for u in us)) * 100
        print(f'{g:24} {len(us):5} {len(e):5} {q([u["est"] for u in e], .5):7.1f} '
              f'{q([u["work"] for u in us], .5):8.2f} {q(r, .5):8.3f} {q(r, .2):5.2f} {q(r, .8):6.2f} '
              f'{(sum(1 for x in r if x <= 1) / len(r) * 100 if r else float("nan")):4.0f}% '
              f'{q([u["owner"] for u in us], .5):8.2f} {host:4.0f}%')


seen = set()
checked = []        # the approval and tick ids one analyse() call looked up in `seen`
units_meta = {'steps': 0, 'with_est': 0, 'ticked': 0, 'plans': 0, 'sessions': 0, 'projects': set()}
COUNTS = ('steps', 'with_est', 'ticked', 'plans', 'sessions')


def cached_analyse(path, units, cache, stats):
    """analyse() through a per-file cache (2.30.0: a release reran the whole 22 GB of transcripts, 50 s and
    2.2 GB, to move 10716 steps to 10751). An entry holds a file's units, its counts and the ids it looked up;
    it stands for the file only while its size and mtime match and none of those ids is already in `seen`
    from an earlier file (a resumed session's copy), so the cross-file dedup gives what a cold run gives."""
    st = os.stat(path)
    e = cache.get(path)
    if e and e['size'] == st.st_size and e['mtime_ns'] == st.st_mtime_ns and not seen.intersection(e['checked']):
        units.extend(e['units'])
        for k in COUNTS:
            units_meta[k] += e['meta'][k]
        if e['project']:
            units_meta['projects'].add(e['project'])
        seen.update(e['checked'])
        stats['hit'] += 1
        return
    before = {k: units_meta[k] for k in COUNTS}
    n, seen_before = len(units), set(seen)
    del checked[:]
    analyse(path, units)
    stats['parsed'] += 1
    if seen_before.intersection(checked):
        cache.pop(path, None)       # a copy of an earlier file: its result depends on the order, never cached
        return
    cache[path] = {'size': st.st_size, 'mtime_ns': st.st_mtime_ns, 'units': units[n:], 'checked': list(checked),
                   'meta': {k: units_meta[k] - before[k] for k in COUNTS},
                   'project': os.path.dirname(path) if units_meta['plans'] > before['plans'] else None}


def from_mod(store_dir):
    """The records the plan-progress mod keeps under the store key `steps`. Those before its 0.11.0 carry no `form`: a step
    left open charged its time to every later one, so they are counted and left out."""
    recs, old = [], 0
    for path in glob.glob(os.path.join(store_dir, 'plan-progress_*.json')):
        try:
            data = json.load(open(path))
        except (OSError, ValueError):
            continue
        kept = [r for r in data.get('steps', []) if isinstance(r, dict)]
        recs += [r for r in kept if r.get('form') == 2]
        old += sum(1 for r in kept if r.get('form') != 2)
    print(f'mod records: {len(recs)} ticks, {sum(r.get("n", 1) for r in recs)} steps; {old} ticks before 0.11.0 left out')
    groups = {}
    for r in recs:
        groups.setdefault(r.get('model', '?'), []).append(r)
    print(f'{"model":24} {"ticks":>5} {"est":>4} {"med est":>7} {"med work":>8} {"work/est":>8} '
          f'{"<=est":>5} {"wait total":>10} {"host%":>5}')
    for m in sorted(groups, key=lambda g: -len(groups[g])):
        us = groups[m]
        e = [u for u in us if u.get('est')]
        r = [u['work'] / u['est'] for u in e]
        host = sum(u.get('host', 0) for u in us) / max(1e-9, sum(u.get('work', 0) for u in us)) * 100
        print(f'{m:24} {len(us):5} {len(e):4} {q([u["est"] for u in e], .5):7.1f} '
              f'{q([u.get("work", 0) for u in us], .5):8.2f} {q(r, .5):8.3f} '
              f'{(sum(1 for x in r if x <= 1) / len(r) * 100 if r else float("nan")):4.0f}% '
              f'{sum(u.get("wait", 0) for u in us):10.1f} {host:4.0f}%')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--since', default='2026-10-12')
    ap.add_argument('--root', default=os.path.expanduser('~/.claude/projects'))
    ap.add_argument('--from-mod', action='store_true')
    ap.add_argument('--store', default=os.path.expanduser('~/.claude/plugins/store'))
    ap.add_argument('--cache', default=os.path.join(os.environ.get('XDG_CACHE_HOME') or os.path.expanduser('~/.cache'),
                                                    'llm_slop_rules', 'plan_timing.json'))
    ap.add_argument('--no-cache', action='store_true', help='a cold run: the cache is neither read nor written')
    args = ap.parse_args()
    if args.from_mod:
        return from_mod(args.store)
    cut = dt.datetime.fromisoformat(args.since).timestamp()
    # The cache is keyed by this script's own text: a changed analysis never reads an old result.
    key = hashlib.sha256(open(__file__, 'rb').read()).hexdigest()
    cache = {}
    if not args.no_cache:
        try:
            data = json.load(open(args.cache))
            cache = data['files'] if data.get('key') == key else {}
        except (OSError, ValueError, KeyError, TypeError):
            cache = {}
    stats = {'hit': 0, 'parsed': 0}
    units = []
    paths = [p for p in glob.glob(os.path.join(args.root, '*', '*.jsonl')) if os.path.getmtime(p) >= cut]
    for path in paths:
        cached_analyse(path, units, cache, stats)
    print(f'cache: {stats["hit"]} files read from it, {stats["parsed"]} parsed'
          + (' (--no-cache)' if args.no_cache else ''), file=sys.stderr)
    if not args.no_cache:
        live = set(paths)
        folder = os.path.dirname(os.path.abspath(args.cache))
        # The cache holds the names of projects: its folder and the file (mkstemp's 0600) are the owner's alone.
        os.makedirs(folder, mode=0o700, exist_ok=True)
        if os.path.basename(folder) == 'llm_slop_rules':
            os.chmod(folder, 0o700)
        fd, tmp = tempfile.mkstemp(dir=folder, prefix='plan_timing.')
        with os.fdopen(fd, 'w') as f:
            json.dump({'key': key, 'files': {p: e for p, e in cache.items() if p in live}}, f)
        os.replace(tmp, args.cache)
    m = units_meta
    print(f'transcripts with an approved checklist plan: {m["sessions"]} sessions in '
          f'{len(m["projects"])} project dirs; plans {m["plans"]}; open steps {m["steps"]}, '
          f'with an estimate {m["with_est"]}, ticked and matched {m["ticked"]}; units {len(units)} '
          f'(a unit = one tick call, {sum(u["n"] for u in units)} steps)')
    table('by model (the model that generated most of the unit)', group(units, 'model'))
    table('by task kind (largest share of work time: llm = generation, host = Bash, read, edit, web, agent)',
          group(units, 'kind'))
    table('by the estimate of the unit (minutes)', {b: [u for u in units if u['est'] and lo <= u['est'] <= hi]
                                                     for b, lo, hi in (('est <= 5', 0, 5), ('est 6-15', 6, 15),
                                                                       ('est 16-30', 16, 30), ('est > 30', 31, 10**6))})
    table('by day of the tick', group(units, 'day'))
    table('all', {'all': units})
    print('\n' + calibration(units))
    per = [statistics.median(u['work'] / u['est'] for u in us)
           for us in group([u for u in units if u['est']], 'project').values() if len(us) >= 10]
    if per:
        print(f'\nprojects with 10+ estimated units: {len(per)}; their median work/est: '
              f'min {min(per):.3f}, median {statistics.median(per):.3f}, max {max(per):.3f}')
    e = [u for u in units if u['est']]
    if e:
        print(f'\ntotals over estimated units: estimated {sum(u["est"] for u in e):.0f} min, '
              f'work {sum(u["work"] for u in e):.1f} min, owner wait {sum(u["owner"] for u in e):.1f} min, '
              f'wall {sum(u["wall"] for u in e):.1f} min; '
              f'median work/est {statistics.median(u["work"] / u["est"] for u in e):.3f}')


def calibration(units):
    """The line `make bump` writes into rule 26 (2.40.0, the owner: "they probably need recalibration after switching from
    opus 5.5 to 5.6"; the two take 0.14 and 0.37 of an estimate, and one number for both was wrong for each). It counts the
    units of the model that did the most estimated ones in the last 14 days with a tick; with under 30 of them, or under 5
    dominated by host commands, all units of all models."""
    dated = [u for u in units if u['est'] and u['day']]
    who, mine = 'all models', units
    if dated:
        last = dt.date.fromisoformat(max(u['day'] for u in dated))
        since = (last - dt.timedelta(days=13)).isoformat()
        lately = group([u for u in dated if u['day'] >= since], 'model')
        top = max(sorted(lately), key=lambda m: len(lately[m]))
        found = [u for u in units if u['model'] == top]
        est = [u for u in found if u['est']]
        if len(est) >= 30 and sum(u['kind'] == 'host' for u in est) >= 5:
            who, mine = top, found
    ratio = {k: [u['work'] / u['est'] for u in mine if u['est'] and k in ('all', u['kind'])] for k in ('all', 'host')}
    return (f'calibration: {who}, {sum(u["n"] for u in mine)} steps, all {q(ratio["all"], .5):.2f}, '
            f'host {q(ratio["host"], .5):.2f}')


def group(units, field):
    g = {}
    for u in units:
        g.setdefault(u[field], []).append(u)
    return g


if __name__ == '__main__':
    sys.exit(main())
