"""Exercise arrival pages and both call branches on an isolated GPU desktop."""
from pathlib import Path
import json
import re
import sys
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / 'unreal-lakeside'
sys.path.insert(0, str(ROOT / 'tools/capture'))
import desktop

branch = sys.argv[1] if len(sys.argv) > 1 else 'missed'
if branch not in ('answered', 'missed'):
    raise SystemExit('Use answered or missed')
listing = subprocess.check_output(['tasklist', '/FI', 'IMAGENAME eq UnrealEditor.exe', '/FO', 'CSV', '/NH'])
if b'"unrealeditor.exe"' in listing.lower():
    raise SystemExit('UnrealEditor.exe is running; close the test/editor before starting another GPU run')
out = Path(tempfile.mkdtemp(prefix='arrival-' + branch + '-', dir=PROJECT / 'Saved'))
cmd = [r'D:\ue5.9\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe',
       str(PROJECT / 'LakesideCottageUE.uproject'), '-game', '-windowed',
       '-ResX=1600', '-ResY=900', '-nosplash', '-AgentMode', '-unattended',
       '-ExitTimeout=150', '-NoProgressTimeout=120', f'-UserDir={out}',
       '-LakesideSave=DisplayTrial', '-ArrivalQA', '-ExecCmds=Lakeside.DisplayQA']
if branch == 'answered':
    cmd.append('-AnswerCall')
print(out, flush=True)
with (out / 'console.out').open('wb') as stream:
    status = desktop.run(cmd, stream, 180)
log = (out / 'Saved/Logs/LakesideCottageUE.log').read_text(encoding='utf-8-sig', errors='replace')
assert status == 0, status
result = json.loads(next((out / 'Saved/Logs').glob('*.result.json')).read_text(encoding='utf-8-sig'))
assert result['reason'] == 'ok' and result['log']['errors'] == 0, (result['reason'], result['log']['errors'])
assert 'ArrivalQA completed answer=' + str(int(branch == 'answered')) in log
assert 'ArrivalQA four left clicks unlocked walking' in log
assert not re.search(r'LogLakeside: Error:', log)
assert 'Arrival ringtone component playing=1' in log
assert 'Arrival ringtone stopped playing=0' in log
walk = re.search(r'ArrivalQA call after ([\d.]+)s walk', log)
assert walk and float(walk[1]) >= 25, 'Call interrupted adaptation time'
if branch == 'missed':
    start = float(re.search(r'Arrival ringing started at ([\d.]+)', log)[1])
    end = float(re.search(r'Arrival missed call converted to SMS at ([\d.]+)', log)[1])
    assert 14.98 <= end - start <= 15.2, end - start
else:
    assert 'Arrival answered; ringtone stopped' in log
    assert 'Arrival missed call converted' not in log
report = {'branch': branch, 'exit_code': status, 'quiet_walk_seconds': float(walk[1]),
          'ring_seconds': round(end-start, 3) if branch == 'missed' else None,
          'screenshots': [str(p.relative_to(out)) for p in out.rglob('*.png')]}
(out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
print(json.dumps(report, indent=2))
