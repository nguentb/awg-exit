#!/usr/bin/env bash
# Native systemd agent, using a reviewed, vendored upstream installer.
set -Eeuo pipefail
cd "$(dirname "$0")/.."
[[ $EUID == 0 ]] || { echo 'Run with sudo'; exit 1; }
source /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 24.04 ]] || { echo 'Ubuntu 24.04 required'; exit 1; }
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl python3 tar coreutils
if command -v docker >/dev/null && [[ -n $(docker ps -q --filter label=com.docker.compose.project=awg-exit --filter label=com.docker.compose.service=beszel-agent) ]]; then
  echo 'A local Docker agent is already running. Stop that agent before installing a second binary agent.' >&2
  exit 1
fi
source .env.example
[[ ! -f .env ]] || source .env
export BESZEL_INSTALL_VERSION=${BESZEL_VERSION:-0.21.2}
python3 - <<'PY'
import importlib.util,json,os,subprocess
from pathlib import Path
spec=importlib.util.spec_from_file_location('agent_config','scripts/agent-config.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
data=module.validate(json.loads(module.CONFIG.read_text()))
args=['bash','vendor/beszel/install-agent.sh','-v',os.environ['BESZEL_INSTALL_VERSION'],
      '-k',data['key'],'-t',data['token'],'-url',data['hub_url'],'-p',str(data['port']),
      '--auto-update','false']
subprocess.run(args,check=True)
PY
systemctl is-active --quiet beszel-agent
echo 'Beszel binary agent is running: systemctl status beszel-agent'
echo 'Check the system status in your Beszel Hub.'
