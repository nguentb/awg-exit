"""Exercise the interactive program without installing services or touching /etc."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    for name in ['menu.sh', '.env.example']:
        shutil.copyfile(repo/name, root/name)
    env = {**os.environ, 'CI': 'true'}

    def run(args, answers):
        result = subprocess.run(['bash', 'menu.sh', *args], input=answers,
                                text=True, capture_output=True, cwd=root, env=env)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    def config():
        code = 'import os,json; print(json.dumps({k:os.environ[k] for k in ["DOMAIN","ACME_EMAIL","WG_PORT","WG_DEFAULT_ADDRESS","WG_DEFAULT_DNS","LANG","PASSWORD_HASH","MONITOR_EMAIL"]}))'
        result = subprocess.run(['bash', '-c', 'set -a; source .env; python3 -c "$1"', 'test', code],
                                cwd=root, env=env, capture_output=True, text=True, check=True)
        return json.loads(result.stdout)

    output = run([], '0\n')
    assert '1)' in output and '2)' in output and '0)' in output
    assert not (root/'.env').exists()
    output = run([], '2\n0\n0\n')
    assert 'Chi Hub' in output and 'Hub + Agent' in output and 'Chi Agent' in output
    assert not (root/'.env').exists()

    answers = '\n'.join(['vpn.menu.test', 'admin@menu.test', '', '99999', '9443',
                         '10.30.40.x', '', '', '', '']) + '\n'
    output = run(['--configure-only', 'wg'], answers)
    data = config()
    assert data['WG_PORT'] == '9443' and data['WG_DEFAULT_ADDRESS'] == '10.30.40.x'
    assert data['WG_DEFAULT_DNS'] == '9.9.9.9' and data['LANG'] == 'en'
    assert data['PASSWORD_HASH'].startswith('$2a$12$')
    assert data['PASSWORD_HASH'] not in output
    assert 'chua hop le' in output
    assert (root/'.env').stat().st_mode & 0o777 == 0o600

    # Empty answers preserve values, including the exact hash and custom subnet.
    run(['--configure-only', 'wg'], '\n' * 9)
    assert config() == data
    assert list((root/'.runtime/env-backups').iterdir())

    run(['--configure-only', 'beszel'], '\n\nmonitor@menu.test\n')
    after = config()
    assert after['MONITOR_EMAIL'] == 'monitor@menu.test'
    assert after['PASSWORD_HASH'] == data['PASSWORD_HASH']
    assert after['WG_PORT'] == data['WG_PORT']

print('Menu: exit, defaults, input validation, bcrypt preservation, backup and separate Beszel settings verified.')
