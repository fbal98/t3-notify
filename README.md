# t3-notify for T3 Code on Omarchy

On Omarchy Linux, `t3-notify` pauses T3 Code mobile push notifications and Live Activity updates from this computer while you work. In automatic mode, publishing resumes when you lock Hyprland or leave the keyboard and mouse idle for three minutes.

An approval request that arrives while publishing is off may never reach your phone. Lock your screen before walking away to skip the three-minute delay.

For setting up T3 Connect, iOS Live Activities, and Android notifications, see the official [T3 Code mobile notifications docs](https://t3.codes/docs/mobile-notifications).

## Requirements

- A Linux Wayland desktop whose compositor supports `ext_idle_notifier_v1` (built for Omarchy on Hyprland)
- T3 Code installed at `~/.t3/bin/t3`, signed in to T3 Connect, with mobile notifications and agent publishing enabled
- `systemd --user` and Python 3, plus `jq` and `hyprctl`
- `omarchy-hyprland-session-locked` for screen lock detection (if the command is missing or fails, `t3-notify` assumes the screen is locked and keeps publishing enabled)
- Build tools for compiling `idle.c`: `cc`, `wayland-scanner`, `libwayland-client`, and `wayland-protocols` (`/usr/share/wayland-protocols/staging/ext-idle-notify/ext-idle-notify-v1.xml`)

## Install

Enable **Publish agent activity** in T3 Code under **Settings → Sharing & access** before installing. Run these commands as your desktop user.

```sh
git clone https://github.com/fbal98/t3-notify.git
cd t3-notify
sh install.sh
~/.local/bin/t3-notify status
```

To remove the service and installed files later:

```sh
sh uninstall.sh
```

Uninstalling keeps your saved mode file at `~/.config/t3-notify/mode`.

## How it works

`t3-notify` has three parts:

1. `idle` (compiled from `idle.c`) connects to Wayland, binds `wl_seat` and `ext_idle_notifier_v1`, and watches for 3 minutes (`180000` ms) of input inactivity. When the compositor supports version 2 of the protocol, it uses `ext_idle_notifier_v1_get_input_idle_notification` and falls back to version 1 otherwise. It writes `active` on startup and prints `idle` or `active` as state changes.
2. `t3-notify --watch` runs under `systemd --user` as `t3-notify.service`. Once per second it reads events from `idle`, checks `omarchy-hyprland-session-locked`, and reads `~/.config/t3-notify/mode`. Whenever the desired publishing state changes, it runs `~/.t3/bin/t3 connect publish` or `~/.t3/bin/t3 connect publish --disable`. Every 120 seconds it queries `~/.t3/bin/t3 connect status --json` to catch changes made outside the service. If T3 is unavailable, it logs the error and retries in 10 seconds.
3. `t3-notify --restore` runs in `ExecStopPost` of `t3-notify.service`. When the service stops, crashes, or the graphical session ends, it turns publishing back on unless your mode is `always-off`.

If the T3 CLI is unavailable, publishing can stay off until the next successful update. The service handles sensor failures as follows.

- The watcher starts in the idle state until `idle` reports `active`.
- Any lock-check exit code other than `1`, a timeout, or a missing `omarchy-hyprland-session-locked` binary counts as locked.
- If `idle` disconnects, `t3-notify` exits, `ExecStopPost` restores publishing, and systemd restarts the service after 5 seconds.

## Manual modes

Check the current mode, service state, and live T3 publishing state:

```sh
t3-notify status
```

Running `t3-notify` with no arguments prints the same status output.

Switch modes from the terminal:

```sh
t3-notify auto
t3-notify always-on
t3-notify always-off
```

| Mode | Behavior |
| --- | --- |
| `auto` | Default. Disables publishing while active and unlocked; enables publishing when idle for 3 minutes or locked. |
| `always-on` | Keeps publishing enabled even while you are active at the desktop. |
| `always-off` | Keeps publishing disabled even when idle, locked, or after the service stops. |

Setting a mode writes `~/.config/t3-notify/mode` atomically and starts `t3-notify.service`. The running watcher picks up the new mode in about a second.

## Build and test

Compile the Wayland idle helper directly:

```sh
sh build.sh
```

Run the unit tests:

```sh
python3 -m unittest discover
sh test_install.sh
```

## Troubleshooting

Check status and service logs first:

```sh
t3-notify status
systemctl --user status t3-notify.service
journalctl --user -u t3-notify.service -n 50
```

### First install fails because publishing is disabled

Enable T3 Connect and turn on "Publish agent activity" in T3 Code using the [official mobile notifications docs](https://t3.codes/docs/mobile-notifications). Confirm it is active before running `sh install.sh`:

```sh
~/.t3/bin/t3 connect status --json
```

Look for `"publishAgentActivity": true`.

### Phone still gets notifications or Live Activities while you are at the desk

- Run `t3-notify status` and confirm the mode is `auto` and the service is `active`.
- Check the lock helper directly while unlocked: `omarchy-hyprland-session-locked; echo $?`. It must exit with `1` when unlocked. Any other exit code or a missing command makes `t3-notify` treat the session as locked and leave publishing on.
- Verify that the `idle` helper works in your Wayland session by running `~/.local/lib/t3-notify/idle 5000` (or `./idle 5000` in the repo after `sh build.sh`) and waiting 5 seconds without input.

### Missed approvals or no mobile notifications when away

- Run `t3-notify status`. If the mode is `always-off`, switch back with `t3-notify auto` or `t3-notify always-on`.
- Confirm `~/.t3/bin/t3 connect status --json` shows `"publishAgentActivity": true`.
- If publishing is enabled but your phone still receives nothing, check T3 Connect sign-in and device notification permissions in the [T3 Code mobile notifications docs](https://t3.codes/docs/mobile-notifications).

### Wayland idle sensor exits or logs "Wayland idle sensor disconnected"

Run `~/.local/lib/t3-notify/idle 5000` from a terminal inside your Wayland session and inspect its exit code:

- Exit `1`: could not connect to the Wayland display (`WAYLAND_DISPLAY` is missing or invalid in the `systemd --user` environment).
- Exit `2`: compositor roundtrip failed, or `wl_seat` / `ext_idle_notifier_v1` is not exposed by the compositor.
- Exit `3`: the Wayland compositor closed the connection.

### Logs show "T3 unavailable, retrying in 10 seconds"

Verify that `~/.t3/bin/t3` exists and `~/.t3/bin/t3 connect status --json` returns valid JSON within 8 seconds. Once T3 responds again, `t3-notify` reconciles automatically.

## For coding agents

See the [development guide](AGENTS.md) and [project index](llms.txt).

## License

MIT. See [LICENSE](LICENSE).
