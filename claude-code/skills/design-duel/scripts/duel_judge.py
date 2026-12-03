#!/usr/bin/env python3
"""Pairwise, position-shuffled design judging with a frozen prompt and a decision threshold.

  duel_judge.py prepare <manifest.json> <outdir> [--allow-mismatch]
  duel_judge.py run <outdir> [--jobs N]
  duel_judge.py score <outdir>

Manifest (JSON):
  id, surface, platform        what the screens are for, in neutral words (never "ours", "new", "proposed")
  sides.ours / sides.theirs    {"fidelity": "captured|composite|drawn", "frames": [image paths]}
  tasks                        task strings; each names frames on both sides as {ours:N} / {theirs:N}
  panel                        list of {"lane": "claude|codex", "model", "effort", "persona"}
  seed                         int; fixes the side shuffle
  aa                           true for an A/A control (theirs = a copy of ours)
  holdout                      true for a verdict round: needs prompt_sha and theirs_sha, refuses mixed fidelity,
                               refuses a task set already used for a hold-out, prints the verdict only
  prompt_sha / theirs_sha      refuse if templates/judge-pairwise.md or the opponent's frames changed
  spec_sha (optional)          refuse if surface, platform or tasks changed
  screens (optional)           screen-library keys this duel covers (e.g. "web/home"); inferred from either side's frames
                               under the local config's screen_library root when absent
  board (optional)             link to the board, recorded in the duel log

Duel log: when the local config ($DUEL_LAUNCH_CONFIG) names "duel_log", prepare and score append one JSON line
each (time, kind, id, screens, verdict) so a staleness scan can see which screens were duelled. Logging never
blocks judging.
Launchers: commands in $DUEL_LAUNCH_CONFIG (default ~/.claude/design-duel.local.json, {"claude": [...], "codex": [...]}),
called as `cmd MODEL EFFORT BRIEF OUT_JSON [IMAGES...]`. Without one, plain `claude -p` / `codex exec` run.
The verdict threshold is a decision rule, not a calibrated probability: WIN needs the 90% t-interval over judge
means above zero, a mean of at least MIN_EFFECT and at least MIN_JUDGES valid judges.
"""
import glob, hashlib, json, os, random, re, shutil, statistics, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE = os.path.join(HERE, '..', 'templates', 'judge-pairwise.md')
FIDELITY = ('captured', 'composite', 'drawn')
LINE = re.compile(r'^\**T(\d+)\**\s*:\s*\**(X|Y|SAME)\**\s*\|\s*conf\s*([123])\s*\|\s*frames?\s*([^|]*)\|(.*)$', re.I)
POLISH = re.compile(r'^\**POLISH\**\s*:\s*\**(X|Y|SAME)', re.I)
REF = re.compile(r'\{(ours|theirs):(\d+)\}')
ANSWER = re.compile(r'^\**T(\d+)\**\s*:', re.I)
MARK = '.duel-judge-run'
T90 = {1: 6.314, 2: 2.920, 3: 2.353, 4: 2.132, 5: 2.015, 6: 1.943, 7: 1.895, 8: 1.860, 9: 1.833, 10: 1.812}
MIN_JUDGES, SD_FLOOR, MIN_EFFECT = 4, 0.35, 0.25


def die(msg):
    sys.exit('duel_judge: ' + msg)


def sha_files(paths):
    h = hashlib.sha256()
    for p in paths:
        h.update(open(p, 'rb').read())
    return h.hexdigest()


def sha_text(*parts):
    return hashlib.sha256('\x00'.join(parts).encode()).hexdigest()


def prepare(manifest, outdir, allow_mismatch=False):
    m = json.load(open(manifest))
    outdir = os.path.abspath(outdir)
    ours, theirs = m['sides']['ours'], m['sides']['theirs']
    if m.get('aa'):
        theirs = dict(ours)
    for side in (ours, theirs):
        if side['fidelity'] not in FIDELITY:
            die(f"fidelity must be one of {FIDELITY}, got {side['fidelity']!r}")
        for f in side['frames']:
            if not os.path.isfile(f):
                die(f'missing frame {f}')
    if not m.get('tasks') or not m.get('panel'):
        die('a manifest needs at least one task and one judge')
    holdout = bool(m.get('holdout'))
    prompt_sha, theirs_sha = sha_files([TEMPLATE]), sha_files(theirs['frames'])
    spec_sha = sha_text(m['surface'], m['platform'], *m['tasks'])
    if holdout and not (m.get('prompt_sha') and m.get('theirs_sha')):
        die('a hold-out manifest must pin prompt_sha and theirs_sha (copy them from round 1 meta.json)')
    if m.get('prompt_sha') and m['prompt_sha'] != prompt_sha:
        die('judge prompt changed since this duel froze it; rerun the latest round under both prompts as a control')
    if m.get('theirs_sha') and m['theirs_sha'] != theirs_sha:
        die("the opponent's frames changed; the opponent is frozen for the whole duel")
    if m.get('spec_sha') and m['spec_sha'] != spec_sha:
        die('surface, platform or tasks changed since this spec was frozen')
    provisional = ours['fidelity'] != theirs['fidelity']
    if provisional and (holdout or not allow_mismatch):
        die(f"fidelity mismatch ({ours['fidelity']} vs {theirs['fidelity']}): judges can favour the side that looks finished. "
            'Compare like with like. Dev rounds only: --allow-mismatch marks the result PROVISIONAL')
    count = {'ours': len(ours['frames']), 'theirs': len(theirs['frames'])}
    for t, task in enumerate(m['tasks'], 1):
        refs = REF.findall(task)
        if not ({'ours', 'theirs'} <= {s for s, _ in refs}):
            die(f'task {t} must name at least one frame on each side, e.g. "(see {{ours:1}} and {{theirs:2}})"')
        for s, n in refs:
            if not 1 <= int(n) <= count[s]:
                die(f'task {t} names {{{s}:{n}}} but that side has {count[s]} frames')
    if os.path.isdir(outdir) and os.listdir(outdir) and not os.path.isfile(os.path.join(outdir, MARK)):
        die(f'{outdir} exists and was not made by this script; pick a new folder')
    if holdout:
        log = os.path.join(os.path.dirname(os.path.abspath(manifest)), 'holdout-log.jsonl')
        used = [json.loads(l) for l in open(log)] if os.path.isfile(log) else []
        if any(u['spec_sha'] == spec_sha for u in used):
            die('this hold-out task set was already used; write new hold-out tasks before judging again')
        if len(used) >= 3 and not os.environ.get('DUEL_OWNER_APPROVED_MORE_HOLDOUTS'):
            die("3 hold-out rounds already ran for this duel; more need the owner's yes")
        with open(log, 'a') as f:
            f.write(json.dumps({'id': m.get('id'), 'spec_sha': spec_sha, 'outdir': outdir}) + '\n')
    panel = m['panel']
    xs = (['ours', 'theirs'] * len(panel))[:len(panel)]  # balanced: half the judges see ours as X
    random.Random(m['seed']).shuffle(xs)
    tmpl = open(TEMPLATE).read()
    shutil.rmtree(outdir, ignore_errors=True)
    os.makedirs(os.path.join(outdir, 'keys'))
    open(os.path.join(outdir, MARK), 'w').close()
    for k, judge in enumerate(panel, 1):
        jd = os.path.join(outdir, f'j{k}')
        os.makedirs(jd)
        x_is = xs[k - 1]
        side = {'X': ours if x_is == 'ours' else theirs, 'Y': theirs if x_is == 'ours' else ours}
        names, images = {'X': [], 'Y': []}, []
        for lab in 'XY':
            for i, f in enumerate(side[lab]['frames'], 1):
                n = f'{lab}-{i:02d}'
                dst = os.path.join(jd, n + os.path.splitext(f)[1].lower())
                shutil.copy(f, dst)
                names[lab].append((n, dst))
                images.append(dst)
        lab_of = {'ours': 'X' if x_is == 'ours' else 'Y', 'theirs': 'Y' if x_is == 'ours' else 'X'}
        sub = lambda r: f'{lab_of[r.group(1)]}-{int(r.group(2)):02d}'
        tasks = [f'T{t}. ' + REF.sub(sub, task) for t, task in enumerate(m['tasks'], 1)]
        task_frames = {t: sorted({sub(r) for r in REF.finditer(task)}) for t, task in enumerate(m['tasks'], 1)}
        codex = judge['lane'] == 'codex'

        def listing(lab):
            if codex:
                return ', '.join(n for n, _ in names[lab]) + ' (attached in this order: all X frames, then all Y frames)'
            return ', '.join(f'{n} = {p}' for n, p in names[lab])
        brief = (tmpl.replace('__SURFACE__', m['surface']).replace('__PLATFORM__', m['platform'])
                 .replace('__PERSONA__', judge['persona']).replace('__X_FRAMES__', listing('X'))
                 .replace('__Y_FRAMES__', listing('Y')).replace('__TASKS__', '\n'.join(tasks)))
        open(os.path.join(jd, 'brief.md'), 'w').write(brief)
        # the key lives outside the judge's folder, so a judge can't read which side is which
        json.dump({'x_is': x_is, 'judge': judge, 'frames': [n for lab in 'XY' for n, _ in names[lab]], 'images': images,
                   'ntasks': len(tasks), 'task_frames': task_frames,
                   'inputs_sha': sha_files([os.path.join(jd, 'brief.md')] + images)},
                  open(os.path.join(outdir, 'keys', f'j{k}.json'), 'w'), indent=1)
    screens = duel_screens(m, ours['frames'] + theirs['frames'])
    json.dump({'id': m.get('id'), 'prompt_sha': prompt_sha, 'theirs_sha': theirs_sha, 'spec_sha': spec_sha,
               'provisional': provisional, 'aa': bool(m.get('aa')), 'holdout': holdout, 'judges': len(panel),
               'fidelity': [ours['fidelity'], theirs['fidelity']], 'screens': screens, 'board': m.get('board')},
              open(os.path.join(outdir, 'meta.json'), 'w'), indent=1)
    log_duel({'kind': 'prepare', 'id': m.get('id'), 'screens': screens, 'board': m.get('board'), 'aa': bool(m.get('aa')),
              'holdout': holdout, 'outdir': outdir})
    if not screens and local_config().get('duel_log'):
        print('duel_judge: no screens named or inferred; add "screens" to the manifest so the duel log counts it',
              file=sys.stderr)
    print(f'prepared {len(panel)} judges in {outdir} (prompt {prompt_sha[:12]}{", PROVISIONAL" if provisional else ""})')


def local_config():
    cfg = os.environ.get('DUEL_LAUNCH_CONFIG', os.path.expanduser('~/.claude/design-duel.local.json'))
    try:
        return json.load(open(cfg)) if os.path.isfile(cfg) else {}
    except ValueError:
        return {}


def launcher(lane):
    return local_config().get(lane)


def duel_screens(m, frames):
    if m.get('screens'):
        return list(m['screens'])
    root = local_config().get('screen_library')
    found = []
    if root:
        root = os.path.realpath(os.path.expanduser(root))
        for f in frames:
            rel = os.path.relpath(os.path.realpath(f), root).split(os.sep)
            if rel[0] != '..' and len(rel) >= 3 and not rel[0].startswith('_'):
                key = rel[0] + '/' + rel[1]
                if key not in found:
                    found.append(key)
    return found


def log_duel(entry):
    path = local_config().get('duel_log')
    if not path:
        return
    try:
        import datetime
        entry = {'at': datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'), **entry}
        with open(os.path.expanduser(path), 'a') as f:
            f.write(json.dumps(entry) + '\n')
    except OSError as e:
        print(f'duel_judge: duel log not written ({e})', file=sys.stderr)


def judge_dirs(outdir):
    meta = json.load(open(os.path.join(outdir, 'meta.json')))
    return meta, [(k, os.path.join(outdir, f'j{k}'), json.load(open(os.path.join(outdir, 'keys', f'j{k}.json'))))
                  for k in range(1, meta['judges'] + 1)]


def run_one(args):
    k, jd, key = args
    j, brief, out = key['judge'], os.path.join(jd, 'brief.md'), os.path.join(jd, 'out.json')
    for stale in (out, out + '.last', out + '.err', os.path.join(jd, 'rc')):
        if os.path.exists(stale):
            os.remove(stale)
    cmd = launcher(j['lane'])
    if cmd:
        rc = subprocess.call(cmd + [j['model'], j['effort'], brief, out] + (key['images'] if j['lane'] == 'codex' else []),
                             cwd=jd, stdin=subprocess.DEVNULL)
    elif j['lane'] == 'claude':
        with open(brief) as i, open(out, 'w') as o:
            rc = subprocess.call(['claude', '-p', '--model', j['model'], '--effort', j['effort'], '--allowedTools', 'Read',
                                  '--output-format', 'json'], stdin=i, stdout=o, cwd=jd)
    else:
        imgs = sum((['-i', p] for p in key['images']), [])
        with open(brief) as i, open(out, 'w') as o:
            rc = subprocess.call(['codex', 'exec', '-m', j['model'], '-c', f"model_reasoning_effort={j['effort']}", '-s', 'read-only',
                                  '--skip-git-repo-check', '--json', '-o', out + '.last'] + imgs + ['-'], stdin=i, stdout=o, cwd=jd)
    open(os.path.join(jd, 'rc'), 'w').write(str(rc))
    return k, rc


def run(outdir, jobs=4):
    meta, dirs = judge_dirs(os.path.abspath(outdir))
    if meta['holdout'] and any(os.path.exists(os.path.join(jd, 'rc')) for _, jd, _ in dirs):
        die('this hold-out round already ran; a new one needs new hold-out tasks')
    for k, jd, key in dirs:
        if sha_files([os.path.join(jd, 'brief.md')] + key['images']) != key['inputs_sha']:
            die(f'j{k} brief or frames changed after prepare; prepare again')
    with ThreadPoolExecutor(jobs) as ex:
        for k, rc in ex.map(run_one, dirs):
            print(f'j{k} rc={rc}')


def read_report(jd, lane):
    out = os.path.join(jd, 'out.json')
    if lane == 'codex':
        text = open(out + '.last').read() if os.path.isfile(out + '.last') else ''
        observed = 'UNKNOWN'
        tid = re.search(r'"thread_id"\s*:\s*"([^"]+)"', open(out).read() if os.path.isfile(out) else '')
        home = os.environ.get('CODEX_HOME', os.path.expanduser('~/.codex'))
        if tid:
            for f in glob.glob(f'{home}/sessions/**/rollout-*{tid.group(1)}.jsonl', recursive=True):
                observed = ','.join(sorted(set(re.findall(r'"model":"([^"]+)"', open(f).read())))) or 'UNKNOWN'
        return text, observed
    try:
        d = json.load(open(out))
        return d.get('result', ''), ','.join(sorted(d.get('modelUsage', {}))) or 'UNKNOWN'
    except Exception:
        return '', 'UNKNOWN'


def check(text, key):
    """Returns (votes by task, polish pick, reason for rejection or None)."""
    votes, polish = {}, None
    for line in text.splitlines():
        line = line.strip().strip('`').strip()
        p = POLISH.match(line)
        if p and polish is None:
            polish = p.group(1).upper()
        r = LINE.match(line)
        if not r:
            if ANSWER.match(line):
                return None, None, f'malformed answer line: {line[:60]}'
            continue
        t, pick = int(r.group(1)), r.group(2).upper()
        if t in votes:
            return None, None, f'answered T{t} twice'
        tokens = [x.strip(' *`.') for x in r.group(4).split(',') if x.strip(' *`.')]
        if not tokens:
            return None, None, f'T{t} cites no frame'
        bad = [x for x in tokens if x not in key['frames']]
        if bad:
            return None, None, f'cites frames that do not exist: {", ".join(sorted(set(bad)))}'
        if not set(tokens) & set(key['task_frames'].get(str(t), key['task_frames'].get(t, []))):
            return None, None, f'T{t} cites none of the frames the task names'
        votes[t] = pick
    if set(votes) != set(range(1, key['ntasks'] + 1)):
        return None, None, f'answered tasks {sorted(votes)}, expected 1..{key["ntasks"]}'
    return votes, polish, None


def score(outdir):
    outdir = os.path.abspath(outdir)
    meta, dirs = judge_dirs(outdir)
    judges, rejected, xpicks, polish, same = [], [], [], [], 0
    for k, jd, key in dirs:
        lane = key['judge']['lane']
        text, observed = read_report(jd, lane)
        name = f"j{k} {lane}:{key['judge']['model']} (observed {observed})"
        rcf = os.path.join(jd, 'rc')
        rc = open(rcf).read().strip() if os.path.isfile(rcf) else 'missing'
        votes, pol, why = (None, None, f'launch rc={rc}') if rc != '0' else check(text, key)
        if why:
            rejected.append(f'{name}: {why}')
            continue
        own = lambda v: 'same' if v == 'SAME' else ('ours' if (v == 'X') == (key['x_is'] == 'ours') else 'theirs')
        vals = [{'ours': 1, 'theirs': -1, 'same': 0}[own(v)] for v in votes.values()]
        same += vals.count(0)
        xpicks += [v == 'X' for v in votes.values() if v != 'SAME']
        if pol:
            polish.append(own(pol))
        judges.append({'judge': name, 'persona': key['judge']['persona'], 'mean': statistics.mean(vals), 'votes': vals})
    n = len(judges)
    res = {'id': meta.get('id'), 'valid_judges': n, 'rejected': rejected, 'provisional': meta['provisional'], 'aa': meta['aa']}
    if n < 2:
        res['verdict'] = 'INSUFFICIENT'
    else:
        means = [j['mean'] for j in judges]
        mu = statistics.mean(means)
        half = T90.get(n - 1, T90[10]) * max(statistics.stdev(means), SD_FLOOR) / n ** 0.5
        lo, hi = mu - half, mu + half
        same_rate = same / sum(len(j['votes']) for j in judges)
        if n < MIN_JUDGES:
            verdict = 'INSUFFICIENT'
        elif lo > 0 and mu >= MIN_EFFECT:
            verdict = 'WIN'
        elif hi < 0 and mu <= -MIN_EFFECT:
            verdict = 'LOSS'
        else:
            verdict = 'TIE'
        if meta['provisional'] and verdict in ('WIN', 'LOSS'):
            verdict = 'PROVISIONAL-' + verdict  # mixed fidelity: never a win
        res.update(verdict=verdict, mean=round(mu, 3), interval90=[round(lo, 3), round(hi, 3)], same_rate=round(same_rate, 2),
                   for_ours=sum(m > 0 for m in means), for_theirs=sum(m < 0 for m in means),
                   x_rate=round(sum(xpicks) / len(xpicks), 2) if xpicks else None,
                   polish_ours_rate=round(polish.count('ours') / len(polish), 2) if polish else None, judges=judges)
    if meta['holdout']:
        # the designer sees the verdict only; nothing to tune against
        res = {'id': res['id'], 'verdict': res['verdict'], 'valid_judges': n, 'rejected': len(rejected)}
    json.dump(res, open(os.path.join(outdir, 'verdict.json'), 'w'), indent=1)
    log_duel({'kind': 'holdout' if meta['holdout'] else ('aa' if meta['aa'] else 'dev'), 'id': res['id'],
              'screens': meta.get('screens', []), 'board': meta.get('board'), 'verdict': res.get('verdict'),
              'outdir': outdir})
    print(json.dumps({k: v for k, v in res.items() if k != 'judges'}, indent=1))


if __name__ == '__main__':
    a = sys.argv[1:]
    if len(a) < 2:
        die(__doc__)
    if a[0] == 'prepare' and len(a) >= 3:
        prepare(a[1], a[2], '--allow-mismatch' in a)
    elif a[0] == 'run':
        run(a[1], int(a[a.index('--jobs') + 1]) if '--jobs' in a else 4)
    elif a[0] == 'score':
        score(a[1])
    else:
        die(__doc__)
