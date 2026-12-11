"""Structured Beszel binary-agent input; no pasted shell commands are executed."""
import base64
import getpass
import json
import os
from pathlib import Path
from urllib.parse import urlsplit

CONFIG = Path('.runtime/binary-agent/config.json')

def validate(data):
    url = data['hub_url'].rstrip('/')
    parsed = urlsplit(url)
    _ = parsed.port  # Raises ValueError for malformed/out-of-range ports.
    if parsed.scheme not in ('https', 'http') or not parsed.hostname or parsed.username or parsed.password or parsed.query or parsed.fragment:
        raise ValueError('Hub URL must be http(s)://host[/monitor] without credentials/query/fragment')
    if any(c.isspace() or c in '\\"\'`$;' for c in url):
        raise ValueError('Hub URL contains unsupported characters')
    key = data['key'].split()
    if len(key) < 2 or key[0] != 'ssh-ed25519': raise ValueError('Use the ssh-ed25519 public key shown by the Hub')
    try: decoded = base64.b64decode(key[1], validate=True)
    except Exception as exc: raise ValueError('Invalid public key base64') from exc
    if len(decoded) < 32: raise ValueError('Public key is too short')
    token = data['token']
    if not token or not all(c.isascii() and (c.isalnum() or c in '-_.=') for c in token):
        raise ValueError('Copy the agent token from Beszel Hub')
    port = int(data.get('port', 45876))
    if not 1 <= port <= 65535: raise ValueError('Agent port must be 1..65535')
    return dict(hub_url=url, key=' '.join(key[:2]), token=token, port=port)

def prompt():
    old = json.loads(CONFIG.read_text()) if CONFIG.exists() else {}
    print('Copy Hub URL, public key va token tu Add System trong Beszel. Khong dan ca lenh shell.')
    while True:
        data = {}
        for name, label, default in [('hub_url','Hub URL',old.get('hub_url','https://monitor.example.com')),('key','Public key (ssh-ed25519 ...)',old.get('key','')),('port','Cong agent',str(old.get('port',45876)))]:
            value=input(f'{label} [{default}]: ').strip()
            data[name]=value or default
        label='Token [Enter giu token hien tai]: ' if old.get('token') else 'Token: '
        data['token']=(getpass.getpass(label) if os.isatty(0) else input(label)) or old.get('token','')
        try: data=validate(data)
        except (ValueError, KeyError) as exc:
            print(f'Gia tri chua hop le: {exc}')
            continue
        CONFIG.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        CONFIG.write_text(json.dumps(data)+'\n')
        CONFIG.chmod(0o600)
        print('Da luu cau hinh agent (quyen 600).')
        return

if __name__ == '__main__':
    try: prompt()
    except (EOFError, KeyboardInterrupt): raise SystemExit('Da huy cau hinh agent.')
