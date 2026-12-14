# AGENTS.md

On Omarchy Linux, `t3-notify` pauses T3 Code mobile push notifications and Live Activity updates from this computer while you work. In automatic mode, publishing resumes when you lock Hyprland or leave the keyboard and mouse idle for three minutes.

An approval request that arrives while publishing is off may never reach your phone. Lock your screen before walking away to skip the three-minute delay.

`t3-notify` manages T3 Code mobile notification publishing (`publishAgentActivity`) from Linux Wayland idle state and screen lock state. It disables publishing while the user is active at an unlocked desktop and re-enables publishing when idle, locked, or stopped so the user does not miss mobile alerts, Live Activities, or approval prompts.

Official T3 mobile notifications reference: `https://t3.codes/docs/mobile-notifications`.

## Files

- `t3-notify`: Python 3 CLI and daemon (`--watch`, `--restore`, `status`, `auto`, `always-on`, `always-off`).
- `idle.c`: C Wayland client using `ext_idle_notifier_v1` (v2 input idle when available, v1 fallback). Default timeout is `180000` ms (overridable via `argv[1]`). Prints unbuffered `active` on start, then `idle` or `active`. Exit codes: `1` display connect failed, `2` missing `wl_seat` or `ext_idle_notifier_v1`, `3` Wayland dispatch ended.
- `build.sh`: runs `wayland-scanner` against `/usr/share/wayland-protocols/staging/ext-idle-notify/ext-idle-notify-v1.xml` to generate `protocol.h` and `protocol.c`, then compiles `idle` via `cc -Wall -O2 ... -lwayland-client`.
- `t3-notify.service`: `systemd --user` unit bound to `graphical-session.target`. Runs `%h/.local/lib/t3-notify/t3-notify --watch` and restores publishing on stop with `ExecStopPost=%h/.local/lib/t3-notify/t3-notify --restore`.
- `install.sh`: installs the binary, script, and user service. Requires T3 publishing to already be enabled on first install.
- `uninstall.sh`: removes installed files and service while keeping `~/.config/t3-notify/mode`.
- `LICENSE`: MIT license.

## Commands

```sh
sh build.sh
python3 -m unittest discover
sh test_install.sh
```

CLI commands once installed:

```sh
t3-notify status
t3-notify auto
t3-notify always-on
t3-notify always-off
```

## Invariants

Keep these safety rules intact when changing code or unit files:

1. Default toward publishing enabled on uncertainty or failure so users do not miss mobile approval prompts or alerts:
   - `watch()` initializes `idle = True` until `./idle` prints `active`.
   - `locked()` runs `omarchy-hyprland-session-locked` (2s timeout) and treats any exit code other than `1`, any `OSError`, or any timeout as locked (`True`).
   - `t3-notify --restore` (invoked by `ExecStopPost`) enables publishing for every mode except `always-off`.
2. Keep mode writes atomic. `t3-notify` writes `~/.config/t3-notify/mode.<pid>` and calls `replace()` onto `~/.config/t3-notify/mode` so the 1-second loop in `watch()` never reads a partial file.
3. Preserve `uninstall.sh` behavior of keeping `~/.config/t3-notify/mode`.
4. Keep drift resync and backoff behavior in `watch()`:
   - Re-reads `~/.t3/bin/t3 connect status --json` every 120 seconds.
   - On T3 CLI failure (`OSError`, `SubprocessError`, `ValueError`, `KeyError`), clears cached `applied` state and backs off 10 seconds.
   - Changing desired target resets backoff immediately.
   - If the `idle` process closes stdout or emits anything other than `idle\n` or `active\n`, raise and exit so systemd runs `ExecStopPost` and restarts after `RestartSec=5`.
5. Keep paths consistent across `t3-notify`, `t3-notify.service`, `install.sh`, and `uninstall.sh`:
   - T3 CLI: `~/.t3/bin/t3`
   - Mode file: `~/.config/t3-notify/mode`
   - Service binary directory: `~/.local/lib/t3-notify/` (contains `t3-notify` and `idle`)
6. Treat `protocol.h`, `protocol.c`, and `idle` as generated artifacts from `sh build.sh`. Do not hand-edit `protocol.h` or `protocol.c`.

## Debugging

```sh
t3-notify status
systemctl --user status t3-notify.service
journalctl --user -u t3-notify.service -n 50
~/.t3/bin/t3 connect status --json
omarchy-hyprland-session-locked; echo $?
~/.local/lib/t3-notify/idle 5000
```

Common failure modes:
- First install fails if `publishAgentActivity` is false in T3 Code; enable it first per `https://t3.codes/docs/mobile-notifications`.
- Publishing stays on while active if mode is `always-on`, the service is inactive, `omarchy-hyprland-session-locked` is absent or returns non-`1`, or `idle` fails to connect to Wayland.
- Missing mobile alerts when away usually means mode is `always-off` or T3 Connect / mobile notification setup needs attention outside `t3-notify`.
