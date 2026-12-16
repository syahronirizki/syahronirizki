# CI/CD on the always-on home device

Every workflow in this repo runs on **one self-hosted runner**: the device that
stays online 24 hours. Jobs target it with the labels `self-hosted` + `always-on`.

| Workflow | Trigger | Runs on |
|---|---|---|
| `ci.yml` — compile, `--selfcheck`, SVG + README link checks | every push, manual | always-on device |
| `stats.yml` — regenerate `assets/*.svg` and commit | daily 22:17 UTC (~05:17 WIB), push to the script, manual | always-on device |

## 1. Install the runner on the device

### Linux (server, mini PC, Raspberry Pi)

Needs `curl`, `tar`, `git`, `python3` (3.8+) and `sudo`.

```bash
git clone https://github.com/syahronirizki/syahronirizki && cd syahronirizki
# token: repo Settings → Actions → Runners → New self-hosted runner (value after --token)
RUNNER_TOKEN=<token> bash scripts/runner/setup-linux.sh
```

The script downloads the latest runner for the CPU (x64 / arm64 / arm), registers
it with the label `always-on`, and installs it as a systemd service, so it starts
on boot and restarts on crash. Override with `RUNNER_NAME`, `RUNNER_DIR` or
`RUNNER_LABELS` if needed.

### Windows or macOS

Follow GitHub's page at **Settings → Actions → Runners → New self-hosted runner**,
and when `config` asks for labels, enter `always-on`. Then:

- Windows: answer **Y** to "run as service" during `config.cmd`.
- macOS: `./svc.sh install && ./svc.sh start`.

Make sure `python3` and `git` are on the PATH.

## 2. Check it

Settings → Actions → Runners should list the device as **Idle**. Then
Actions → CI → *Run workflow* and watch it pick up on the device.

## Keep the device 24/7

- Turn off sleep and hibernate. Laptops: keep it running with the lid closed.
- Set the BIOS to power back on after an outage, if it has that option.
- The runner updates itself. You don't need to reinstall it for new versions.

## If the device is offline

Queued jobs wait for the runner for up to 24 hours, then fail. A missed daily
stats refresh does no harm, because the old cards stay in place. If you need a
run while the device is down, start the workflow manually and pick
**runner: github**. That one run goes to a GitHub-hosted `ubuntu-latest` machine.

## Security (this repo is public)

- No workflow is triggered by `pull_request`. A fork's PR would otherwise run
  its own code on your home machine. Keep it that way.
- Each job is also gated with `if: github.repository == 'syahronirizki/syahronirizki'`,
  so copies of this repo in forks never queue jobs.
- In Settings → Actions → General, set *Fork pull request workflows* to
  **Require approval for all external contributors**.
- Run the runner as a normal user, not root or Administrator. Don't keep other
  secrets in that user's home folder.
- `METRICS_TOKEN` stays a repo secret. The runner gets it only while the stats
  job runs.
