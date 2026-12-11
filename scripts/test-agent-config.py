import base64
import importlib.util
import json
import os
from pathlib import Path
import struct
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('agent_config', root/'scripts/agent-config.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
raw = struct.pack('>I',11)+b'ssh-ed25519'+struct.pack('>I',32)+bytes(range(32))
key = 'ssh-ed25519 '+base64.b64encode(raw).decode()
good = dict(hub_url='https://monitor.test/monitor/',key=key+' local comment',token='test-token-123',port='45876')
data = module.validate(good)
assert data['hub_url'] == 'https://monitor.test/monitor'
assert data['key'] == key and data['port'] == 45876
for field, value in [('hub_url','https://host/$(touch /tmp/no)'),('hub_url','file:///etc/passwd'),('hub_url','https://a:b@host'),('hub_url','https://host:99999'),('token','a;echo test'),('key','curl https://host | sh'),('port','65536')]:
    try: module.validate({**good,field:value})
    except ValueError: pass
    else: raise AssertionError(f'Accepted invalid {field}')
with tempfile.TemporaryDirectory() as tmp:
    result=subprocess.run(['python3',str(root/'scripts/agent-config.py')],cwd=tmp,
        input=f'https://monitor.test/monitor\n{key}\n\ntest-token-123\n',text=True,capture_output=True,check=True)
    config=Path(tmp)/'.runtime/binary-agent/config.json'
    assert json.loads(config.read_text())['port'] == 45876
    assert config.stat().st_mode & 0o777 == 0o600
print('Binary agent: structured URL/key/token input and private config verified.')
