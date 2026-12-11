"""Test the real updater against a local Git remote, without network/services."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

source = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    env = {**os.environ, 'CI': 'true', 'GIT_CONFIG_NOSYSTEM': '1', 'GIT_CONFIG_GLOBAL': str(root/'gitconfig')}
    def run(args, cwd=None, check=True):
        return subprocess.run(args, cwd=cwd, env=env, text=True, capture_output=True, check=check)
    bare, seed, installed = [root/n for n in ['origin.git', 'seed', 'installed']]
    run(['git','init','--bare','--initial-branch=main',str(bare)])
    seed.mkdir()
    run(['git','init','-b','main'],seed)
    run(['git','config','user.name','CI'],seed)
    run(['git','config','user.email','ci@example.test'],seed)
    (seed/'scripts').mkdir()
    shutil.copyfile(source/'scripts/update.sh', seed/'scripts/update.sh')
    (seed/'.gitignore').write_text('.env\n.runtime/\n')
    (seed/'version.txt').write_text('one')
    run(['git','add','.'],seed)
    run(['git','commit','-m','initial'],seed)
    run(['git','remote','add','origin',str(bare)],seed)
    run(['git','push','-u','origin','main'],seed)
    run(['git','clone',str(bare),str(installed)])
    run(['git','remote','set-url','origin','https://github.com/nguentb/awg-exit.git'],installed)
    run(['git','config',f'url.{bare.as_uri()}.insteadOf','https://github.com/nguentb/awg-exit.git'],installed)
    (installed/'.env').write_text('PASSWORD_HASH=keep-this-exactly\n')
    (installed/'version.txt').read_text()
    (seed/'version.txt').write_text('two')
    run(['git','commit','-am','update'],seed)
    run(['git','push'],seed)
    result = run(['bash','scripts/update.sh'],installed)
    assert (installed/'version.txt').read_text() == 'two'
    assert (installed/'.env').read_text() == 'PASSWORD_HASH=keep-this-exactly\n'
    assert 'Da cap nhat' in result.stdout
    (installed/'version.txt').write_text('local edit')
    result = run(['bash','scripts/update.sh'],installed,check=False)
    assert result.returncode != 0
    assert (installed/'version.txt').read_text() == 'local edit'
print('Updater: fast-forward update, config preservation and dirty-tree protection verified.')
