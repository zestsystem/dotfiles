#!/usr/bin/env python3
"""Pairwise, position-shuffled design judging with a frozen prompt and a decision threshold.

  duel_judge.py prepare <manifest.json> <outdir> [--allow-mismatch]
  duel_judge.py run <outdir> [--jobs N]
  duel_judge.py score <outdir>
  duel_judge.py escalate <outdir>      one more panel for a near-tie hold-out or post-build round (experimental)
  duel_judge.py simulate               synthetic check of the whole stopping rule (no launches, no project data)

Manifest (JSON):
  id, surface, platform        what the screens are for, in neutral words (never "ours", "new", "proposed")
  sides.ours / sides.theirs    {"fidelity": "captured|composite|drawn", "frames": [image paths]}
  tasks                        task strings; each names frames on both sides as {ours:N} / {theirs:N}
  panel                        list of {"lane": "claude|codex", "model", "effort", "persona"}
  seed                         int; fixes the side shuffle
  aa                           true for an A/A control (theirs = a copy of ours)
  holdout                      true for a verdict round: needs prompt_sha and theirs_sha, coverage and data; refuses
                               mixed fidelity and a task set already used; the designer sees the verdict only
  postbuild                    true for the round after a build lands: ours = the built screen, theirs = Today, both
                               captured. Needs "approved_holdout" (the approved hold-out round's folder): it reuses that
                               round's surface, platform, tasks, panel and prompt. A LOSS is a FAIL (regression); a retry
                               needs a new capture of the built screen
  advisory                     "taste" for an advisory brand/taste panel (templates/judge-taste.md, needs "brand");
                               reports a lean, never a WIN or LOSS, never blocks
  coverage                     {state: task number(s) | "skip: reason"} for each of empty, first_run, final, error, role;
                               at least 3 states must map to tasks
  data                         {"ours": {fact: value}, "theirs": {fact: value},
                                "differs_ok": {fact: {"reason": "...", "approved_by": "who, when"}}}: the data each side
                               shows (counts, sizes, sections); every fact on both sides; mismatches refused unless excused
  origin (per side)            "product" (captured, or drawn from the product's real source) or "outside-mock" (any frame
                               traced from or containing a mock made outside the product, AI images included). Required in
                               hold-out and post-build rounds, where an outside mock is refused; a dev round with one is
                               PROVISIONAL
  why_not_captured (per side)  hold-out only: a side that is not captured says why no capture exists (a capture beats a drawing)
  viewports (per side)         ["390x844@3", "1440x900", ...]: the real viewport sizes (and pixel ratio; without one 1, 1.5,
                               2 and 3 are tried) the frames were taken at; with more than one, "frame_viewports" names each
                               frame's viewport in order. Required in hold-out and post-build rounds, the
                               same on both sides, each with a frame; every frame must be that width and at least one
                               screen tall, so it shows the element in its page layout, never a cropped asset
  data_quality                 {"ours": "real|seed|placeholder", "theirs": ...}: required in hold-out and post-build rounds.
                               With seed or placeholder data on either side, a TIE or LOSS (in a post-build round too)
                               reads INCONCLUSIVE and can't escalate; a WIN carries a data_confound note and can't approve a
                               build. A post-build round that was INCONCLUSIVE may rerun on the same build with new captures and
                               real data on both sides
  keeps                        hold-out and post-build: what Today does well, checked before judging. A list of
                               {"today": "the element", "frame": "{theirs:N}", "proposed": "{ours:N}" or
                               "dropped: why", "approved_by": "who, when" (needed for dropped)}; at least one item
  labels                       hold-out and post-build: role and label wording, checked as rules, not voted on. A list of
                               {"shown": "text on screen", "expected": "text its source sets", "frame": "{ours:N}",
                               "source": "where the right wording is set"}; shown != expected is refused. A hold-out task
                               that seems to ask about wording gets a warning (the coordinator rewrites it)
  tasks_by                     hold-out only: "coordinator ..." (who wrote the tasks); designers never write them
  prompt_sha / theirs_sha      refuse if the judge template or the opponent's frames changed (pinned on every hold-out)
  spec_sha (optional)          refuse if surface, platform or tasks changed
  screens (optional)           screen-library keys this duel covers (e.g. "web/home"); inferred from either side's frames
                               under the local config's screen_library root when absent
  board (optional)             link to the board, recorded in the duel log

Round group = the folder holding a duel's manifests (keep hold-out manifests in the coordinator's own group). It keeps:
  holdout-log.jsonl / postbuild-log.jsonl   rounds used (no reuse; a 4th hold-out needs the owner; no retry of one build)
  launches.jsonl      every judge launch; `run` refuses to pass the cap in budget.json ({"cap": N, "approved": "who, when"},
                      default local config "round_group_cap" or 60). Only the owner raises the cap.
  open-losses.md      tasks the opponent won in dev and post-build rounds, as "- [ ]" items; `prepare` refuses the next
                      round until each is ticked "- [x] ... -> what changed" (or "-> accepted by <owner>: why").
  coordinator-losses.md   the same for hold-out rounds; only the coordinator reads it; it gates the next hold-out and
                      post-build round in the group.

Duel log: when the local config ($DUEL_LAUNCH_CONFIG) names "duel_log", prepare and score append one JSON line
each (time, kind, id, screens, verdict) so a staleness scan can see which screens were duelled. Logging never
blocks judging.
Launchers: commands in $DUEL_LAUNCH_CONFIG (default ~/.claude/design-duel.local.json, {"claude": [...], "codex": [...]}),
called as `cmd MODEL EFFORT BRIEF OUT_JSON [IMAGES...]`. Without one, plain `claude -p` / `codex exec` run.
The verdict threshold is a decision rule, not a calibrated probability: WIN needs the 90% t-interval over judge
means above zero and a mean of at least MIN_EFFECT (95% and ESCALATED_MIN_EFFECT after an escalation), with at least
MIN_JUDGES valid judges.
"""
import datetime, fcntl, glob, hashlib, json, os, random, re, shutil, statistics, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATES = {'pairwise': os.path.join(HERE, '..', 'templates', 'judge-pairwise.md'),
             'taste': os.path.join(HERE, '..', 'templates', 'judge-taste.md')}
FIDELITY = ('captured', 'composite', 'drawn')
STATES = ('empty', 'first_run', 'final', 'error', 'role')
LINE = re.compile(r'^\**T(\d+)\**\s*:\s*\**(X|Y|SAME)\**\s*\|\s*conf\s*([123])\s*\|\s*frames?\s*([^|]*)\|(.*)$', re.I)
POLISH = re.compile(r'^\**POLISH\**\s*:\s*\**(X|Y|SAME)', re.I)
REF = re.compile(r'\{(ours|theirs):(\d+)\}')
ANSWER = re.compile(r'^\**T(\d+)\**\s*:', re.I)
TICKED = re.compile(r'^- \[x\] .*->\s*\S.{8,}', re.I)
MARK = '.duel-judge-run'
T90 = {1: 6.314, 2: 2.920, 3: 2.353, 4: 2.132, 5: 2.015, 6: 1.943, 7: 1.895, 8: 1.860, 9: 1.833, 10: 1.812}
T95 = {1: 12.71, 2: 4.303, 3: 3.182, 4: 2.776, 5: 2.571, 6: 2.447, 7: 2.365, 8: 2.306, 9: 2.262, 10: 2.228, 11: 2.201}
MIN_JUDGES, SD_FLOOR, MIN_EFFECT = 4, 0.35, 0.25
ESCALATE_MIN_LEAN = 0.20  # a TIE leaning at least this far may add one more panel; nearer zero it stays a tie
ESCALATED_MIN_EFFECT = 0.33  # the pooled second look also needs a larger mean (see `simulate`)
DEFAULT_CAP = 60
STALE_RUNNING = 2 * 3600  # seconds a reserved launch may stay 'running' before it counts as failed


def die(msg):
    sys.exit('duel_judge: ' + msg)


def sha_files(paths):
    h = hashlib.sha256()
    for p in paths:
        h.update(open(p, 'rb').read())
    return h.hexdigest()


def sha_text(*parts):
    return hashlib.sha256('\x00'.join(parts).encode()).hexdigest()


def now_ts():
    return datetime.datetime.now().timestamp()


def now():
    return datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')


def unresolved(path):
    """Items in a losses file that are not ticked with a "-> what changed" note."""
    if not os.path.isfile(path):
        return []
    return [l.strip() for l in open(path) if re.match(r'^[-*+]?\s*\[.?\]', l.strip()) and not TICKED.match(l.strip())]


def image_size(path):
    """(width, height) of a PNG or JPEG frame, or None."""
    data = open(path, 'rb').read()
    if data[:8] == b'\x89PNG\r\n\x1a\n':
        if len(data) < 33 or data[12:16] != b'IHDR' or int.from_bytes(data[8:12], 'big') != 13:
            return None
        return int.from_bytes(data[16:20], 'big'), int.from_bytes(data[20:24], 'big')
    if data[:2] != b'\xff\xd8':
        return None
    i, n = 2, len(data)
    while i < n:
        if data[i] != 0xFF:
            return None
        while i < n and data[i] == 0xFF:  # fill bytes
            i += 1
        if i >= n:
            return None
        mk = data[i]
        i += 1
        if mk in (0x01, 0xD8) or 0xD0 <= mk <= 0xD7:
            continue
        if mk in (0xD9, 0xDA) or i + 2 > n:
            return None
        ln = int.from_bytes(data[i:i + 2], 'big')
        if ln < 2 or i + ln > n:
            return None
        if mk in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
            if ln < 7:
                return None
            return int.from_bytes(data[i + 5:i + 7], 'big'), int.from_bytes(data[i + 3:i + 5], 'big')
        i += ln
    return None


def frame_ref(v, side, count):
    r = REF.fullmatch(str(v).strip())
    return bool(r and r.group(1) == side and 1 <= int(r.group(2)) <= count[side])


def note(v, n=20):
    return isinstance(v, str) and len(v.strip()) >= n


def checks(m, ours, theirs, kind):
    """Rules learned from real duels (SKILL.md, Learnings): checked before any judge runs."""
    strict = kind in ('holdout', 'postbuild')
    count = {'ours': len(ours['frames']), 'theirs': len(theirs['frames'])}
    for name, side in (('ours', ours), ('theirs', theirs)):
        origin = side.get('origin')
        if origin is not None and origin not in ('product', 'outside-mock'):
            die(f'{name}.origin must be "product" or "outside-mock"')
        if strict and origin is None:
            die(f'a {kind} manifest needs {name}.origin: "product", or "outside-mock" if any frame was traced from or '
                'contains a mock made outside the product')
        if strict and origin == 'outside-mock':
            die(f'{name} uses an outside mock: a verdict round judges the real product (captures, or drawings from its '
                'real source), never an outside mock')
        if kind == 'holdout' and side['fidelity'] != 'captured' and not note(side.get('why_not_captured')):
            die(f'{name} is {side["fidelity"]}: say in {name}.why_not_captured why no capture exists (a capture beats a drawing)')
        vps = side.get('viewports')
        if strict and not vps:
            die(f'a {kind} manifest needs {name}.viewports: the real viewport sizes the frames were taken at, e.g. ["390x844@3"]')
        if vps:
            if not isinstance(vps, list):
                die(f'{name}.viewports must be a list like ["390x844@3", "1440x900"]')
            sizes = []
            for v in vps:
                r = re.fullmatch(r'(\d{3,4})x(\d{3,4})(?:@(\d(?:\.\d{1,3})?))?', str(v))
                if not r:
                    die(f'{name}.viewports: "{v}" is not WIDTHxHEIGHT or WIDTHxHEIGHT@PIXELRATIO')
                ratios = [float(r.group(3))] if r.group(3) else [1, 1.5, 2, 3]
                if not all(0.5 <= k <= 4 for k in ratios):
                    die(f'{name}.viewports: pixel ratio in "{v}" must be between 0.5 and 4')
                sizes.append((v, int(r.group(1)), int(r.group(2)), ratios))
            fv = side.get('frame_viewports')
            if len(vps) > 1 and not (isinstance(fv, list) and len(fv) == len(side['frames']) and set(fv) <= set(vps)):
                die(f'{name} declares several viewports: list "frame_viewports", the viewport of each frame in order')
            seen = set()
            for i, f in enumerate(side['frames']):
                wh = image_size(f)
                if wh is None:
                    die(f'can\'t read the size of {f}; use PNG or JPEG frames')
                want = fv[i] if len(vps) > 1 else vps[0]
                if not any(v == want and abs(wh[0] - vw * k) <= 2 and wh[1] >= vh * k * 0.9 for v, vw, vh, rs in sizes for k in rs):
                    die(f'{f} is {wh[0]}x{wh[1]}px, not a full {want} viewport: judge the element in its page layout '
                        'at a real viewport size (at least one screen tall), never a cropped asset')
                seen.add(want)
            if strict and set(vps) - seen:
                die(f'{name} declares viewport(s) {sorted(set(vps) - seen)} but no frame was taken at them')
    if strict and sorted(map(str, ours.get('viewports') or [])) != sorted(map(str, theirs.get('viewports') or [])):
        die('both sides must be judged at the same viewports')
    dq = m.get('data_quality')
    if dq is not None and not isinstance(dq, dict):
        die('data_quality must be {"ours": "real|seed|placeholder", "theirs": ...}')
    if strict and not dq:
        die(f'a {kind} manifest needs "data_quality": {{"ours": "real|seed|placeholder", "theirs": ...}}')
    if dq and not all(dq.get(s) in ('real', 'seed', 'placeholder') for s in ('ours', 'theirs')):
        die('data_quality.ours and .theirs must each be "real", "seed" or "placeholder"')
    keeps = m.get('keeps')
    if keeps is not None and not isinstance(keeps, list):
        die('keeps must be a list')
    if strict and not keeps:
        die(f'a {kind} manifest needs "keeps": what Today does well, each mapped to where Proposed keeps it, or dropped '
            'with a reason and the owner\'s approval. Diff Today\'s useful elements before judging')
    for i, k in enumerate(keeps or [], 1):
        if not (isinstance(k, dict) and note(k.get('today'), 3) and frame_ref(k.get('frame'), 'theirs', count)):
            die(f'keeps[{i}] needs "today" (the element) and "frame" ({{theirs:N}}, where Today shows it)')
        pr = str(k.get('proposed', '')).strip()
        if pr.lower().startswith('dropped:'):
            if not (note(pr[8:]) and note(k.get('approved_by'), 3)):
                die(f'keeps[{i}] drops "{k["today"]}": give the reason in a sentence and "approved_by" (who, when)')
        elif not frame_ref(pr, 'ours', count):
            die(f'keeps[{i}] "{k["today"]}": "proposed" must be the {{ours:N}} frame that keeps it, or "dropped: why"')
    labels = m.get('labels')
    if labels is not None and not isinstance(labels, list):
        die('labels must be a list')
    if strict and labels is None:
        die(f'a {kind} manifest needs "labels": the role names and labels shown, each with the wording its source sets '
            '(a rule check, not a judge vote); [] only if the frames show none')
    for i, lb in enumerate(labels or [], 1):
        if not (isinstance(lb, dict) and note(lb.get('shown'), 1) and note(lb.get('expected'), 1)
                and frame_ref(lb.get('frame'), 'ours', count) and note(lb.get('source'), 3)):
            die(f'labels[{i}] needs "shown" (the text on screen), "expected" (the text its source sets), "frame" ({{ours:N}}) '
                'and "source" (where the right wording is set)')
        if lb['shown'].strip() != lb['expected'].strip():
            die(f'label "{lb["shown"]}" should read "{lb["expected"]}" ({lb["source"]}); fix the wording before judging')
    if kind == 'holdout':  # a post-build round reuses the approved hold-out's tasks
        for t, task in enumerate(m['tasks'], 1):
            if re.search(r'\b(wording|worded|phrasing|role name|called)\b', REF.sub('', task), re.I):
                print(f'duel_judge: task {t} may ask about wording; labels are a rule check ("labels"), not a judge vote. '
                      'The coordinator rewrites it if so', file=sys.stderr)
        by = m.get('tasks_by')
        if not (isinstance(by, str) and by.strip().lower().startswith('coordinator') and 'designer' not in by.lower()):
            die('a hold-out manifest needs "tasks_by": "coordinator ..." (who wrote the tasks); designers never write or see them')


def validate(m, ours, theirs, kind):
    """Task frames, coverage and data parity. kind is dev, holdout, postbuild, aa or taste."""
    count = {'ours': len(ours['frames']), 'theirs': len(theirs['frames'])}
    for t, task in enumerate(m['tasks'], 1):
        refs = REF.findall(task)
        if not ({'ours', 'theirs'} <= {s for s, _ in refs}):
            die(f'task {t} must name at least one frame on each side, e.g. "(see {{ours:1}} and {{theirs:2}})"')
        for s, n in refs:
            if not 1 <= int(n) <= count[s]:
                die(f'task {t} names {{{s}:{n}}} but that side has {count[s]} frames')
    strict = kind in ('holdout', 'postbuild')
    cov = m.get('coverage')
    if strict and not cov:
        die(f'a {kind} manifest needs "coverage": task number(s) or "skip: reason" for each of {", ".join(STATES)}')
    if cov:
        mapped = 0
        for st in STATES:
            v = cov.get(st)
            if isinstance(v, str):
                if not v.lower().startswith('skip:') or len(v[5:].strip()) < 20:
                    die(f'coverage "{st}": give task number(s), or "skip: <why this state can\'t be shown, in a sentence>"')
                continue
            nums = v if isinstance(v, list) else [v]
            if not nums or not all(isinstance(n, int) and not isinstance(n, bool) and 1 <= n <= len(m['tasks']) for n in nums):
                die(f'coverage "{st}" must name task numbers 1..{len(m["tasks"])} or "skip: reason"')
            mapped += 1
        if mapped < 3:
            die('coverage: at least 3 of the 5 states must be judged by a task; more skips mean the round is not a verdict')
    data = m.get('data')
    if strict and not (data and data.get('ours') and data.get('theirs')):
        die(f'a {kind} manifest needs "data": the facts each side shows (counts, sizes, sections), so the sides are comparable')
    if data and kind != 'aa':
        ok, missing = data.get('differs_ok', {}), object()
        for fact in sorted(set(data.get('ours', {})) | set(data.get('theirs', {}))):
            a, b = data.get('ours', {}).get(fact, missing), data.get('theirs', {}).get(fact, missing)
            for v in (a, b):
                if v is not missing and not isinstance(v, (str, int, float, bool, type(None))):
                    die(f'data "{fact}": values must be plain text, numbers, true/false or null')
            if a is missing or b is missing:
                die(f'data "{fact}" is listed for one side only; state it for both')
            if a != b:
                ex = ok.get(fact)
                if not (isinstance(ex, dict) and isinstance(ex.get('reason'), str) and len(ex['reason'].strip()) >= 20
                        and isinstance(ex.get('approved_by'), str) and len(ex['approved_by'].strip()) >= 3):
                    die(f'data mismatch on "{fact}": ours {a!r} vs theirs {b!r}. Make the sides show the same data, or excuse '
                        f'it in data.differs_ok["{fact}"] = {{"reason": "...", "approved_by": "who, when"}}')


def copy_frames(outdir, ours, theirs):
    """Freeze the round's inputs: frames are copied once, and every judge (escalation included) uses these copies."""
    fd = os.path.join(outdir, 'frames')
    os.makedirs(fd)
    out = {}
    for name, side in (('ours', ours), ('theirs', theirs)):
        paths = []
        for i, f in enumerate(side['frames'], 1):
            dst = os.path.join(fd, f'{name}-{i:02d}{os.path.splitext(f)[1].lower()}')
            shutil.copy(f, dst)
            paths.append(dst)
        out[name] = dict(side, frames=paths)
    return out['ours'], out['theirs']


def make_judges(outdir, m, ours, theirs, panel, seed, start, template):
    xs = (['ours', 'theirs'] * len(panel))[:len(panel)]  # balanced: half the judges see ours as X
    random.Random(seed).shuffle(xs)
    tmpl = open(template).read()
    for i, judge in enumerate(panel):
        k = start + i
        jd = os.path.join(outdir, f'j{k}')
        os.makedirs(jd)
        x_is = xs[i]
        side = {'X': ours if x_is == 'ours' else theirs, 'Y': theirs if x_is == 'ours' else ours}
        names, images = {'X': [], 'Y': []}, []
        for lab in 'XY':
            for n_, f in enumerate(side[lab]['frames'], 1):
                n = f'{lab}-{n_:02d}'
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
                 .replace('__BRAND__', m.get('brand', '')).replace('__PERSONA__', judge['persona'])
                 .replace('__X_FRAMES__', listing('X')).replace('__Y_FRAMES__', listing('Y'))
                 .replace('__TASKS__', '\n'.join(tasks)))
        open(os.path.join(jd, 'brief.md'), 'w').write(brief)
        # the key lives outside the judge's folder, so a judge can't read which side is which
        json.dump({'x_is': x_is, 'judge': judge, 'frames': [n for lab in 'XY' for n, _ in names[lab]], 'images': images,
                   'ntasks': len(tasks), 'task_frames': task_frames,
                   'inputs_sha': sha_files([os.path.join(jd, 'brief.md')] + images)},
                  open(os.path.join(outdir, 'keys', f'j{k}.json'), 'w'), indent=1)


def bind_postbuild(m):
    """A post-build round reuses the approved hold-out's surface, platform, tasks, panel and prompt."""
    src = m.get('approved_holdout')
    if not src or not os.path.isfile(os.path.join(src, 'manifest.json')):
        die('a post-build manifest needs "approved_holdout": the folder of the hold-out round that approved the design')
    hm, hmeta = json.load(open(os.path.join(src, 'manifest.json'))), json.load(open(os.path.join(src, 'meta.json')))
    if hmeta.get('kind') != 'holdout':
        die(f'{src} is not a hold-out round')
    hv = json.load(open(os.path.join(src, 'verdict.json'))) if os.path.isfile(os.path.join(src, 'verdict.json')) else {}
    if hv.get('verdict') != 'WIN':
        die(f'{src} did not end in a WIN, so there is no approved design to check the build against')
    if hv.get('data_confound'):
        die(f'{src} won on {hv["data_confound"]}; a design win needs real data, so rerun that hold-out with real data first')
    if sha_files([os.path.join(src, 'manifest.json')] + hm['sides']['ours']['frames'] + hm['sides']['theirs']['frames']) != hmeta.get('inputs_sha'):
        die(f'{src} was changed after it was judged')
    if not (isinstance(m.get('approved_by'), str) and len(m['approved_by'].strip()) >= 3):
        die('a post-build manifest needs "approved_by": who approved the design for building, and when')
    if not str(m.get('build', '')).strip():
        die('a post-build manifest needs "build": the commit or build id that was captured')
    m['_holdout_group'] = hmeta['group']
    for k in ('surface', 'platform', 'tasks', 'panel', 'coverage'):
        if k in m and m[k] != hm.get(k):
            die(f'post-build "{k}" differs from the approved hold-out; leave it out and it is reused')
        m[k] = hm.get(k)
    if m.get('prompt_sha', hmeta['prompt_sha']) != hmeta['prompt_sha']:
        die('post-build prompt_sha differs from the approved hold-out')
    m['prompt_sha'] = hmeta['prompt_sha']
    return m


def prepare(manifest, outdir, allow_mismatch=False):
    m = json.load(open(manifest))
    outdir, group = os.path.abspath(outdir), os.path.dirname(os.path.abspath(manifest))
    holdout, postbuild, taste = bool(m.get('holdout')), bool(m.get('postbuild')), m.get('advisory') == 'taste'
    if sum([holdout, postbuild, taste, bool(m.get('aa'))]) > 1:
        die('a round is one of: dev, aa, holdout, postbuild, advisory taste')
    if m.get('advisory') and not taste:
        die('the only advisory panel is "taste"')
    if postbuild:
        m = bind_postbuild(m)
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
    if taste and len(m.get('brand', '').strip()) < 20:
        die('a taste panel needs "brand": a few sentences in the owner\'s words on the brand\'s voice and look')
    kind = 'holdout' if holdout else 'postbuild' if postbuild else 'taste' if taste else 'aa' if m.get('aa') else 'dev'
    template = TEMPLATES['taste' if taste else 'pairwise']
    prompt_sha, ours_sha, theirs_sha = sha_files([template]), sha_files(ours['frames']), sha_files(theirs['frames'])
    spec_sha = sha_text(m['surface'], m['platform'], *m['tasks'])
    if holdout and not (m.get('prompt_sha') and m.get('theirs_sha')):
        die('a hold-out manifest must pin prompt_sha and theirs_sha (copy them from round 1 meta.json)')
    if postbuild and not (ours['fidelity'] == theirs['fidelity'] == 'captured'):
        die('a post-build round compares captures only: the built screen on staging vs Today')
    if m.get('prompt_sha') and m['prompt_sha'] != prompt_sha:
        die('judge prompt changed since this duel froze it; rerun the latest round under both prompts as a control')
    if m.get('theirs_sha') and m['theirs_sha'] != theirs_sha:
        die("the opponent's frames changed; the opponent is frozen for the whole duel")
    if m.get('spec_sha') and m['spec_sha'] != spec_sha:
        die('surface, platform or tasks changed since this spec was frozen')
    provisional = ours['fidelity'] != theirs['fidelity']
    if provisional and (holdout or postbuild or not allow_mismatch):
        die(f"fidelity mismatch ({ours['fidelity']} vs {theirs['fidelity']}): judges can favour the side that looks finished. "
            'Compare like with like. Dev rounds only: --allow-mismatch marks the result PROVISIONAL')
    validate(m, ours, theirs, kind)
    checks(m, ours, theirs, kind)
    if not provisional and 'outside-mock' in (ours.get('origin'), theirs.get('origin')):
        provisional = True  # a dev round with an outside mock is never a win
    if kind == 'dev' and not m.get('keeps'):
        print('duel_judge: no "keeps" list: diff what Today does well against Proposed before judging', file=sys.stderr)
    if kind != 'aa':
        gates = [os.path.join(group, 'open-losses.md')]
        if kind in ('holdout', 'postbuild'):
            gates.append(os.path.join(m.get('_holdout_group') or group, 'coordinator-losses.md'))
        for g in gates:
            left = unresolved(g)
            if left:
                die(f'{len(left)} unresolved loss(es) in {g}: fix each and tick it '
                    '"- [x] ... -> what changed" (or "-> accepted by <owner>: why") before the next round')
    lock = GroupLock(group).__enter__()  # held until the round is written: reuse checks, logs and the folder together
    if os.path.isdir(outdir) and os.listdir(outdir) and not os.path.isfile(os.path.join(outdir, MARK)):
        die(f'{outdir} exists and was not made by this script; pick a new folder')
    if os.path.isfile(os.path.join(outdir, 'meta.json')) and json.load(open(os.path.join(outdir, 'meta.json'))).get('kind') in ('holdout', 'postbuild'):
        die(f'{outdir} holds a verdict round; verdict rounds are never overwritten, pick a new folder')
    if holdout or postbuild:
        log = os.path.join(group, f'{kind}-log.jsonl')
        used = [json.loads(l) for l in open(log)] if os.path.isfile(log) else []
        if holdout and any(u['spec_sha'] == spec_sha for u in used):
            die('this hold-out task set was already used; write new hold-out tasks before judging again')
        if holdout and len(used) >= 3 and not os.environ.get('DUEL_OWNER_APPROVED_MORE_HOLDOUTS'):
            die("3 hold-out rounds already ran for this duel; more need the owner's yes")
        def inconclusive(u):
            vp = os.path.join(u.get('outdir', ''), 'verdict.json')
            return os.path.isfile(vp) and json.load(open(vp)).get('verdict', '').startswith('INCONCLUSIVE')
        if postbuild:
            same = [u for u in used if u.get('build') == m['build']]
            if any(u['ours_sha'] == ours_sha for u in used):
                die('this capture was already judged; capture the build afresh')
            real = (m.get('data_quality') or {}) == {'ours': 'real', 'theirs': 'real'}
            if same and not (all(inconclusive(u) for u in same) and len(same) < 3 and real):
                die('this build was already judged; a retry needs a new build, captured afresh (only a round that was '
                    'INCONCLUSIVE on seed data may be rerun on the same build, with new captures and real data on both '
                    'sides, twice at most)')
        with open(log, 'a') as f:
            f.write(json.dumps({'at': now(), 'id': m.get('id'), 'spec_sha': spec_sha, 'ours_sha': ours_sha,
                                'theirs_sha': theirs_sha, 'build': m.get('build'), 'outdir': outdir}) + '\n')
    shutil.rmtree(outdir, ignore_errors=True)
    os.makedirs(os.path.join(outdir, 'keys'))
    open(os.path.join(outdir, MARK), 'w').close()
    ours, theirs = copy_frames(outdir, ours, theirs)
    frozen = dict(m, sides={'ours': ours, 'theirs': theirs})
    json.dump(frozen, open(os.path.join(outdir, 'manifest.json'), 'w'), indent=1)
    make_judges(outdir, frozen, ours, theirs, m['panel'], m['seed'], 1, template)
    screens = duel_screens(m, m['sides']['ours']['frames'] + m['sides']['theirs']['frames'])
    json.dump({'id': m.get('id'), 'kind': kind, 'group': group, 'prompt_sha': prompt_sha, 'theirs_sha': theirs_sha,
               'spec_sha': spec_sha, 'provisional': provisional, 'aa': kind == 'aa', 'holdout': holdout,
               'judges': len(m['panel']), 'escalated': False, 'tasks': m['tasks'], 'holdout_group': m.get('_holdout_group'),
               'inputs_sha': sha_files([os.path.join(outdir, 'manifest.json')] + ours['frames'] + theirs['frames']),
               'fidelity': [ours['fidelity'], theirs['fidelity']],
               'data_quality': m.get('data_quality'), 'screens': screens, 'board': m.get('board')},
              open(os.path.join(outdir, 'meta.json'), 'w'), indent=1)
    lock.__exit__()
    log_duel({'kind': 'prepare', 'id': m.get('id'), 'screens': screens, 'board': m.get('board'), 'aa': kind == 'aa',
              'holdout': holdout, 'outdir': outdir})
    if not screens and local_config().get('duel_log'):
        print('duel_judge: no screens named or inferred; add "screens" to the manifest so the duel log counts it',
              file=sys.stderr)
    print(f'prepared {len(m["panel"])} {kind} judges in {outdir} (prompt {prompt_sha[:12]}{", PROVISIONAL" if provisional else ""})')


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
        entry = {'at': now(), **entry}
        with open(os.path.expanduser(path), 'a') as f:
            f.write(json.dumps(entry) + '\n')
    except OSError as e:
        print(f'duel_judge: duel log not written ({e})', file=sys.stderr)


def judge_dirs(outdir):
    meta = json.load(open(os.path.join(outdir, 'meta.json')))
    # rounds prepared by an older version of this script
    meta.setdefault('kind', 'holdout' if meta.get('holdout') else 'aa' if meta.get('aa') else 'dev')
    meta.setdefault('group', os.path.dirname(outdir))
    return meta, [(k, os.path.join(outdir, f'j{k}'), json.load(open(os.path.join(outdir, 'keys', f'j{k}.json'))))
                  for k in range(1, meta['judges'] + 1)]


class GroupLock:
    """Serialises budget checks and launch reservations within one round group."""
    def __init__(self, group):
        self.f = open(os.path.join(group, '.duel-judge.lock'), 'w')

    def __enter__(self):
        fcntl.flock(self.f, fcntl.LOCK_EX)
        return self

    def __exit__(self, *a):
        fcntl.flock(self.f, fcntl.LOCK_UN)
        self.f.close()


def budget(group):
    p = os.path.join(group, 'budget.json')
    default = int(local_config().get('round_group_cap', DEFAULT_CAP))
    cap = default
    if os.path.isfile(p):
        b = json.load(open(p))
        cap = int(b.get('cap', default))
        if cap > default and len(str(b.get('approved', '')).strip()) < 10:
            die(f'{p} raises the cap to {cap} without "approved": who approved it and when')
    lp = os.path.join(group, 'launches.jsonl')
    used = sum(1 for _ in open(lp)) if os.path.isfile(lp) else 0
    return cap, used, lp


def pid_alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True


def launch_state(jd, verdict_round):
    """missing | running | done | failed-retry (a verdict round's one retry is still owed) | failed-final."""
    rcf = os.path.join(jd, 'rc')
    if not os.path.isfile(rcf):
        return 'missing'
    rc = open(rcf).read().split()
    if rc[:1] == ['0']:
        return 'done'
    if rc[:1] == ['running']:
        pid = int(rc[1]) if len(rc) > 1 and rc[1].isdigit() else None
        if pid_alive(pid) if pid else now_ts() - os.path.getmtime(rcf) < STALE_RUNNING:
            return 'running'
        # the launching process died without a result: a failed launch
    if verdict_round and not os.path.exists(os.path.join(jd, 'retried')):
        return 'failed-retry'
    return 'failed-final'


def pending_judges(meta, dirs):
    """Judges to launch now. Never one that is still running. Verdict rounds launch each judge once, plus one retry
    after a failed launch; dev rounds may relaunch."""
    verdict_round = meta['kind'] in ('holdout', 'postbuild')
    out = []
    for d in dirs:
        st = launch_state(d[1], verdict_round)
        if st == 'running' or (verdict_round and st in ('done', 'failed-final')):
            continue
        out.append(d)
    return out


def reports_sha(dirs):
    files = []
    for _, jd, _ in dirs:
        files += [f for f in (os.path.join(jd, 'rc'), os.path.join(jd, 'out.json'), os.path.join(jd, 'out.json.last'))
                  if os.path.isfile(f)]
    return sha_files(files)


def reserve(meta, pending):
    """Under the group lock: check inputs and budget, then record the launches and mark the judges running."""
    for k, jd, key in pending:
        if sha_files([os.path.join(jd, 'brief.md')] + key['images']) != key['inputs_sha']:
            die(f'j{k} brief or frames changed after prepare; prepare again')
    cap, used, lp = budget(meta['group'])
    if used + len(pending) > cap:
        die(f'round group budget: {used} of {cap} launches used, this needs {len(pending)}. '
            f'Ask the owner; on a yes, raise "cap" in {os.path.join(meta["group"], "budget.json")} with "approved": who and when')
    verdict_round = meta['kind'] in ('holdout', 'postbuild')
    with open(lp, 'a') as f:
        for k, jd, key in pending:
            f.write(json.dumps({'at': now(), 'round': meta.get('id'), 'kind': meta['kind'], 'judge': k,
                                'model': key['judge']['model'], 'effort': key['judge']['effort']}) + '\n')
            if verdict_round and launch_state(jd, True) == 'failed-retry':
                open(os.path.join(jd, 'retried'), 'w').close()  # the one retry is used now
            open(os.path.join(jd, 'rc'), 'w').write(f'running {os.getpid()}')
    return used + len(pending), cap


def launch(pending, jobs):
    with ThreadPoolExecutor(jobs) as ex:
        for k, rc in ex.map(run_one, pending):
            print(f'j{k} rc={rc}')


def run_one(args):
    k, jd, key = args
    j, brief, out = key['judge'], os.path.join(jd, 'brief.md'), os.path.join(jd, 'out.json')
    for stale in (out, out + '.last', out + '.err'):
        if os.path.exists(stale):
            os.remove(stale)
    cmd = launcher(j['lane'])

    def spawn(argv, stdin, stdout):
        proc = subprocess.Popen(argv, stdin=stdin, stdout=stdout, cwd=jd)
        open(os.path.join(jd, 'rc'), 'w').write(f'running {proc.pid}')  # the judge process itself owns the launch
        return proc.wait()
    if cmd:
        rc = spawn(cmd + [j['model'], j['effort'], brief, out] + (key['images'] if j['lane'] == 'codex' else []),
                   subprocess.DEVNULL, None)
    elif j['lane'] == 'claude':
        with open(brief) as i, open(out, 'w') as o:
            rc = spawn(['claude', '-p', '--model', j['model'], '--effort', j['effort'], '--allowedTools', 'Read',
                        '--output-format', 'json'], i, o)
    else:
        imgs = sum((['-i', p] for p in key['images']), [])
        with open(brief) as i, open(out, 'w') as o:
            rc = spawn(['codex', 'exec', '-m', j['model'], '-c', f"model_reasoning_effort={j['effort']}", '-s', 'read-only',
                        '--skip-git-repo-check', '--json', '-o', out + '.last'] + imgs + ['-'], i, o)
    open(os.path.join(jd, 'rc'), 'w').write(str(rc))
    return k, rc


def run(outdir, jobs=4):
    outdir = os.path.abspath(outdir)
    meta, dirs = judge_dirs(outdir)
    with GroupLock(meta['group']):
        pending = pending_judges(meta, dirs)
        if not pending:
            die(f'nothing to launch: this {meta["kind"]} round has run (or its judges are still running)')
        used, cap = reserve(meta, pending)
    launch(pending, jobs)
    print(f'round group budget: {used} of {cap} launches used')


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
    """Returns (votes by task, reasons by task, polish pick, reason for rejection or None)."""
    votes, reasons, polish = {}, {}, None
    for line in text.splitlines():
        line = line.strip().strip('`').strip()
        p = POLISH.match(line)
        if p and polish is None:
            polish = p.group(1).upper()
        r = LINE.match(line)
        if not r:
            if ANSWER.match(line):
                return None, None, None, f'malformed answer line: {line[:60]}'
            continue
        t, pick = int(r.group(1)), r.group(2).upper()
        if t in votes:
            return None, None, None, f'answered T{t} twice'
        tokens = [x.strip(' *`.') for x in r.group(4).split(',') if x.strip(' *`.')]
        if not tokens:
            return None, None, None, f'T{t} cites no frame'
        bad = [x for x in tokens if x not in key['frames']]
        if bad:
            return None, None, None, f'cites frames that do not exist: {", ".join(sorted(set(bad)))}'
        if not set(tokens) & set(key['task_frames'].get(str(t), key['task_frames'].get(t, []))):
            return None, None, None, f'T{t} cites none of the frames the task names'
        votes[t], reasons[t] = pick, r.group(5).strip()
    if set(votes) != set(range(1, key['ntasks'] + 1)):
        return None, None, None, f'answered tasks {sorted(votes)}, expected 1..{key["ntasks"]}'
    return votes, reasons, polish, None


def neutral(reason, key):
    """Rewrite X/Y in a judge's reason as [ours]/[theirs], so reasons from different judges read alike."""
    to = {'X': '[ours]' if key['x_is'] == 'ours' else '[theirs]', 'Y': '[theirs]' if key['x_is'] == 'ours' else '[ours]'}
    return re.sub(r'\b([XY])(?:-(\d\d))?(?![\w-])', lambda r: to[r.group(1)] + (f' {r.group(2)}' if r.group(2) else ''), reason)


def decide(means, escalated):
    n = len(means)
    mu = statistics.mean(means)
    table = T95 if escalated else T90  # a second look pays with a stricter threshold
    half = table.get(n - 1, table[max(table)]) * max(statistics.stdev(means), SD_FLOOR) / n ** 0.5
    lo, hi = mu - half, mu + half
    if n < MIN_JUDGES:
        return 'INSUFFICIENT', mu, lo, hi
    effect = ESCALATED_MIN_EFFECT if escalated else MIN_EFFECT
    if lo > 0 and mu >= effect:
        return 'WIN', mu, lo, hi
    if hi < 0 and mu <= -effect:
        return 'LOSS', mu, lo, hi
    return 'TIE', mu, lo, hi


def score(outdir):
    outdir = os.path.abspath(outdir)
    meta, dirs = judge_dirs(outdir)
    snapshot = reports_sha(dirs)
    kind = meta.get('kind', 'holdout' if meta.get('holdout') else 'aa' if meta.get('aa') else 'dev')
    tasks = meta.get('tasks') or []
    per_task = {t: {'ours': 0, 'theirs': 0, 'same': 0, 'theirs_reasons': []} for t in range(1, len(tasks) + 1)}
    judges, rejected, xpicks, polish, same, waiting = [], [], [], [], 0, 0
    for k, jd, key in dirs:
        lane = key['judge']['lane']
        text, observed = read_report(jd, lane)
        name = f"j{k} {lane}:{key['judge']['model']} (observed {observed})"
        st = launch_state(jd, kind in ('holdout', 'postbuild'))
        waiting += st in ('missing', 'running', 'failed-retry')
        votes, reasons, pol, why = (None, None, None, f'launch {st}') if st != 'done' else check(text, key)
        if why:
            rejected.append(f'{name}: {why}')
            continue
        own = lambda v: 'same' if v == 'SAME' else ('ours' if (v == 'X') == (key['x_is'] == 'ours') else 'theirs')
        vals = []
        for t, v in sorted(votes.items()):
            o = own(v)
            vals.append({'ours': 1, 'theirs': -1, 'same': 0}[o])
            if t in per_task:
                per_task[t][o] += 1
                if o == 'theirs':
                    per_task[t]['theirs_reasons'].append(neutral(reasons[t], key))
        same += vals.count(0)
        xpicks += [v == 'X' for v in votes.values() if v != 'SAME']
        if pol:
            polish.append(own(pol))
        judges.append({'judge': name, 'persona': key['judge']['persona'], 'mean': statistics.mean(vals), 'votes': vals})
    n = len(judges)
    res = {'id': meta.get('id'), 'kind': kind, 'valid_judges': n, 'launched': meta['judges'], 'waiting': waiting,
           'rejected': rejected, 'provisional': meta['provisional'], 'aa': kind == 'aa', 'escalated': meta.get('escalated', False),
           'can_escalate': False}
    if waiting:
        res['verdict'] = 'INCOMPLETE'  # judges still running or never launched: no call yet
    elif n < 2:
        res['verdict'] = 'INSUFFICIENT'
    else:
        verdict, mu, lo, hi = decide([j['mean'] for j in judges], meta.get('escalated'))
        if meta['provisional'] and verdict in ('WIN', 'LOSS'):
            verdict = 'PROVISIONAL-' + verdict  # mixed fidelity: never a win
        res['can_escalate'] = (kind in ('holdout', 'postbuild') and not meta.get('escalated') and not meta['provisional']
                               and verdict == 'TIE' and abs(mu) >= ESCALATE_MIN_LEAN and n >= MIN_JUDGES
                               and (kind == 'holdout' or mu < 0))
        dq = meta.get('data_quality') or {}
        fake = [] if kind in ('taste', 'aa') else sorted({dq.get(s) for s in ('ours', 'theirs')} - {'real', None})
        if fake and kind not in ('taste', 'aa'):  # an A/A shows the same data on both sides: nothing to confound
            res['data_confound'] = f"{'/'.join(fake)} data on screen"
            if verdict in ('TIE', 'LOSS'):
                res['can_escalate'] = False  # more judges can't fix fake data
        if kind == 'taste':
            verdict = f'ADVISORY ({"leans ours" if mu > 0.15 else "leans theirs" if mu < -0.15 else "even"})'
        elif kind == 'postbuild':
            # a near-tie leaning toward Today must escalate before any call is made
            verdict = ('PENDING-ESCALATION' if res['can_escalate'] else
                       f"INCONCLUSIVE ({res['data_confound']}; recapture with real data)" if fake and verdict in ('TIE', 'LOSS')
                       else 'FAIL (regression)' if verdict == 'LOSS' else 'PASS' if verdict in ('WIN', 'TIE') else verdict)
        elif fake and verdict in ('TIE', 'LOSS'):
            verdict = f"INCONCLUSIVE ({res['data_confound']}; recapture with real data)"
        means = [j['mean'] for j in judges]
        res.update(verdict=verdict, mean=round(mu, 3), interval=[round(lo, 3), round(hi, 3)],
                   level='95%' if meta.get('escalated') else '90%', same_rate=round(same / sum(len(j['votes']) for j in judges), 2),
                   for_ours=sum(m_ > 0 for m_ in means), for_theirs=sum(m_ < 0 for m_ in means),
                   x_rate=round(sum(xpicks) / len(xpicks), 2) if xpicks else None,
                   polish_ours_rate=round(polish.count('ours') / len(polish), 2) if polish else None, judges=judges)
    res['tasks'] = [{'task': t, 'text': tasks[t - 1], 'ours': c['ours'], 'theirs': c['theirs'], 'same': c['same']}
                    for t, c in per_task.items()]
    lost = [(t, c) for t, c in per_task.items() if c['theirs'] > c['ours']]
    res['today_beat_us'] = [{'task': t, 'text': tasks[t - 1], 'votes': f"{c['theirs']}-{c['ours']}-{c['same']}",
                             'reasons': c['theirs_reasons']} for t, c in lost]
    if kind == 'postbuild' and lost and res['verdict'] == 'PASS':
        res['verdict'] = f'PASS ({len(lost)} task loss(es) to resolve before release)'
    final = res['verdict'] not in ('INCOMPLETE', 'PENDING-ESCALATION') and not res['can_escalate']
    if reports_sha(dirs) != snapshot:
        die('a judge finished while scoring; score again')
    res['reports_sha'] = snapshot
    if lost and final and kind in ('dev', 'postbuild', 'holdout'):
        target = os.path.join(meta['group'], 'coordinator-losses.md' if kind == 'holdout' else 'open-losses.md')
        stamp = f'<!-- round {sha_text(outdir, res["reports_sha"])[:12]} -->'  # once per set of reports
        esc = lambda x: x.replace('->', '→')  # only a disposition note may contain "->"
        with GroupLock(meta['group']):
            if stamp not in (open(target).read() if os.path.isfile(target) else ''):
                lines = [f"- [ ] {meta.get('id')} T{t} ({c['theirs']} theirs / {c['ours']} ours / {c['same']} same): {esc(tasks[t - 1])}\n"
                         + ''.join(f'      - {esc(r)}\n' for r in c['theirs_reasons']) for t, c in lost]
                with open(target, 'a') as f:
                    conf = f' (judged on {res["data_confound"]}: confirm on real data)' if res.get('data_confound') else ''
                    f.write(f'\n## {now()} {kind} {meta.get("id")}{conf} {stamp}\n' + ''.join(lines))
    if kind == 'postbuild' and res['verdict'].startswith('PASS'):
        left = unresolved(os.path.join(meta['group'], 'open-losses.md')) + \
            unresolved(os.path.join(meta.get('holdout_group') or meta['group'], 'coordinator-losses.md'))
        if left:
            res['verdict'] = f'BLOCKED ({len(left)} unresolved loss(es); resolve them, then score again)'
    res['scored_judges'] = meta['judges']
    json.dump(res, open(os.path.join(outdir, 'verdict.json'), 'w'), indent=1)
    log_duel({'kind': kind, 'id': res['id'], 'screens': meta.get('screens', []), 'board': meta.get('board'),
              'verdict': res.get('verdict'), 'outdir': outdir})
    if kind == 'holdout':
        # the designer sees the verdict only; per-task results and reasons are in verdict.json and the group's
        # coordinator-losses.md, for the coordinator
        print(json.dumps({'id': res['id'], 'verdict': res['verdict'], 'valid_judges': n, 'rejected': len(rejected),
                          'can_escalate': res['can_escalate'],
                          **({'data_confound': res['data_confound'] + ': not a design win until rerun on real data'}
                             if res.get('data_confound') else {})}, indent=1))
        if lost and final:
            print(f'duel_judge: {len(lost)} hold-out task(s) lost; see the group\'s coordinator-losses.md (coordinator only)',
                  file=sys.stderr)
    else:
        print(json.dumps({k: v for k, v in res.items() if k != 'judges'}, indent=1))


def escalate(outdir, jobs=4):
    outdir = os.path.abspath(outdir)
    group = json.load(open(os.path.join(outdir, 'meta.json')))['group']
    with GroupLock(group):  # eligibility, budget, new judges and their reservations in one step
        meta, dirs = judge_dirs(outdir)
        vp = os.path.join(outdir, 'verdict.json')
        verdict = json.load(open(vp)) if os.path.isfile(vp) else {}
        if meta.get('escalated') or meta['kind'] not in ('holdout', 'postbuild'):
            die('escalation is once only, and only for a hold-out or post-build round')
        if verdict.get('reports_sha') != reports_sha(dirs) or verdict.get('scored_judges') != meta['judges']:
            die('the reports changed since the last score; score the round again first')
        if not verdict.get('can_escalate'):
            die(f'escalation is only for a complete near-tie (|mean| >= {ESCALATE_MIN_LEAN}; post-build: leaning toward Today)')
        m = json.load(open(os.path.join(outdir, 'manifest.json')))
        sides = m['sides']
        if sha_files([os.path.join(outdir, 'manifest.json')] + sides['ours']['frames'] + sides['theirs']['frames']) != meta['inputs_sha']:
            die("the round's frozen manifest or frames changed since prepare; escalation would judge something else")
        template = TEMPLATES['pairwise']
        if sha_files([template]) != meta['prompt_sha']:
            die('judge prompt changed since this round was prepared')
        cap, used, _ = budget(meta['group'])
        if used + len(m['panel']) > cap:  # checked before adding judges, so a refusal leaves the round as it was
            die(f'round group budget: {used} of {cap} launches used, escalation needs {len(m["panel"])}. '
                f'Ask the owner; on a yes, raise "cap" in {os.path.join(meta["group"], "budget.json")}')
        make_judges(outdir, m, sides['ours'], sides['theirs'], m['panel'], m['seed'] + 1, meta['judges'] + 1, template)
        meta.update(judges=meta['judges'] + len(m['panel']), escalated=True)  # one look only, even if the run fails
        json.dump(meta, open(os.path.join(outdir, 'meta.json'), 'w'), indent=1)
        meta, dirs = judge_dirs(outdir)
        pending = pending_judges(meta, dirs)
        used, cap = reserve(meta, pending)
    print(f'escalated: {len(pending)} more judges; the pooled verdict uses the stricter rule')
    launch(pending, jobs)
    print(f'round group budget: {used} of {cap} launches used')
    score(outdir)


def simulate(trials=20000, judges=6, tasks=3, seed=7):
    """Synthetic check of the whole stopping rule (6 judges at 90%, then one escalation at 95%), with independent judges
    and with judges who share a round-level bias (they see the same screens and share blind spots)."""
    rng = random.Random(seed)

    def panel(p_ours, p_theirs, bias, k):
        po, pt = min(max(p_ours + bias, 0), 1), min(max(p_theirs - bias, 0), 1)
        return [statistics.mean(rng.choices([1, -1, 0], [po, pt, max(1 - po - pt, 0)], k=tasks)) for _ in range(k)]

    print(f'{trials} rounds each, {judges} judges, {tasks} tasks; WIN rate without / with one escalation; escalated share')
    for label, po, pt in (('equal designs', .25, .25), ('small real edge', .35, .15), ('moderate real edge', .45, .10)):
        for shared in (0.0, 0.1):
            w1 = w2 = esc = 0
            for _ in range(trials):
                bias = rng.gauss(0, shared)  # same shift for every judge in this round, both panels
                a = panel(po, pt, bias, judges)
                v, mu, _, _ = decide(a, False)
                w1 += v == 'WIN'
                if v == 'TIE' and abs(mu) >= ESCALATE_MIN_LEAN:
                    esc += 1
                    v = decide(a + panel(po, pt, bias, judges), True)[0]
                w2 += v == 'WIN'
            print(f'  {label:20s} shared bias {shared:.1f}:  {w1 / trials:6.1%} / {w2 / trials:6.1%}   escalated {esc / trials:5.1%}')


if __name__ == '__main__':
    a = sys.argv[1:]
    if a[:1] == ['simulate']:
        simulate()
        sys.exit()
    if len(a) < 2:
        die(__doc__)
    jobs = int(a[a.index('--jobs') + 1]) if '--jobs' in a else 4
    if a[0] == 'prepare' and len(a) >= 3:
        prepare(a[1], a[2], '--allow-mismatch' in a)
    elif a[0] == 'run':
        run(a[1], jobs)
    elif a[0] == 'score':
        score(a[1])
    elif a[0] == 'escalate':
        escalate(a[1], jobs)
    else:
        die(__doc__)
