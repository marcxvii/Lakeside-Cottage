"""Finish eight home errands through real input in a copied, validated QA save."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / 'unreal-lakeside'
sys.path.insert(0, str(ROOT / 'tools/capture'))
import desktop

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--seed', type=Path, required=True)
parser.add_argument('--seed-sha256', required=True, help='Expected SHA256 of the validated home-flow save')
args = parser.parse_args()
listing = subprocess.check_output(['tasklist', '/FI', 'IMAGENAME eq UnrealEditor.exe', '/FO', 'CSV', '/NH'])
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit('UnrealEditor.exe is running; skipping GPU test')

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def real_hashes():
    return {str(p): sha(p) for p in (PROJECT / 'Saved/SaveGames').glob('*') if p.is_file()}

seed = args.seed.resolve()
report = json.loads((seed / 'report.json').read_text(encoding='utf-8'))
assert report['real_saves_unchanged'] and len(report['runs']) == 2
assert all(r['exit_code'] == 0 and r['result']['reason'] == 'ok' and r['result']['log']['errors'] == 0 for r in report['runs'])
assert 'HomeFlowQA resume complete home=8 completed=5 balance=1120' in (seed / 'phase-1.log').read_text(encoding='utf-8')
save = seed / 'Saved/SaveGames/DisplayTrial.sav'
# Pin the selected evidence file and recheck it after both processes.
assert sha(save) == args.seed_sha256.lower(), 'unexpected seed contents'
seed_hash = sha(save)
original = real_hashes()
out = Path(tempfile.mkdtemp(prefix='home-finish-', dir=PROJECT / 'Saved'))
(out / 'Saved/SaveGames').mkdir(parents=True)
shutil.copy2(save, out / 'Saved/SaveGames/DisplayTrial.sav')
print(out, flush=True)
base = ['D:/ue5.9/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe',
        str(PROJECT / 'LakesideCottageUE.uproject'), '-game', '-windowed',
        '-ResX=1600', '-ResY=900', '-nosplash', '-AgentMode', '-unattended',
        '-ExitTimeout=180', '-NoProgressTimeout=60', f'-UserDir={out}',
        '-LakesideSave=DisplayTrial', '-HomeFlowShot', '-HomeFinish', '-ExecCmds=Lakeside.DisplayQA']
runs = []
for phase in (0, 1):
    logs = out / 'Saved/Logs'
    for old in logs.glob('*.result.json'):
        old.unlink()
    with (out / f'console-{phase}.out').open('wb') as stream:
        status = desktop.run(base + (['-HomeResume'] if phase else []), stream, 180)
    result = json.loads(next(logs.glob('*.result.json')).read_text(encoding='utf-8-sig'))
    log = (logs / 'LakesideCottageUE.log').read_text(encoding='utf-8-sig')
    (out / f'phase-{phase}.log').write_text(log, encoding='utf-8')
    (out / f'phase-{phase}.result.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
    assert real_hashes() == original and sha(save) == seed_hash, 'protected saves changed'
    assert status == 0 and result['reason'] == 'ok' and result['log']['errors'] == 0, {
        'exit_code': status, 'reason': result['reason'], 'log': result['log']}
    assert f'HomeFinishQA complete resume={phase} home=0 balance=1120 bonus=0' in log
    assert all(f'HomeFinishQA stage={i} ' in log for i in range(11 if phase else 0, 19))
    if not phase:
        assert 'HomeFinishQA bag throw launched' in log
        assert 'HomeFinishQA bag missed throw returned' in log
        assert 'HomeFinishQA bag manual drop stable' in log
    shots = sorted(p.name for p in (out / 'Saved/Screenshots/WindowsEditor').glob('finish_*.png'))
    required = [f'finish_{"restart_" if phase else ""}{i:02}.png' for i in ([11, 12, 15, 16, 17] if phase else [4, 8, 11, 12, 15, 16, 17])]
    assert all(p in shots for p in required)
    runs.append({'phase': phase, 'exit_code': status, 'result': result, 'screenshots': required,
                 'save_sha256': sha(out / 'Saved/SaveGames/DisplayTrial.sav')})
    print(f'Home finish phase {phase} passed', flush=True)
(out / 'report.json').write_text(json.dumps({'seed': str(seed), 'seed_sha256': seed_hash,
    'real_saves_unchanged': True, 'runs': runs}, ensure_ascii=False, indent=2), encoding='utf-8')
print(out / 'report.json')
