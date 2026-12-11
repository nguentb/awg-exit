# Beszel native agent installer

`install-agent.sh` and `LICENSE` are copied unchanged from henrygd/beszel v0.21.2,
commit c97759f0ca4badc824ab0ff43f1571cc3c8f3a72.
https://github.com/henrygd/beszel/tree/v0.21.2/supplemental/scripts

The wrapper passes only validated fields as individual process arguments, never
executes a user-pasted shell command, pins the requested version and disables
automatic version changes. The upstream installer downloads and verifies the
binary archive, then creates its systemd service on Ubuntu.
