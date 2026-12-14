#!/bin/sh
set -eu
dir="$HOME/.local/lib/t3-notify"
bin="$HOME/.local/bin/t3-notify"
[ "$(readlink "$bin")" = "$dir/t3-notify" ] || { echo "No matching install found." >&2; exit 1; }
systemctl --user disable --now t3-notify.service
rm -f "$HOME/.config/systemd/user/t3-notify.service" "$bin" "$dir/idle" "$dir/t3-notify"
rmdir "$dir" 2>/dev/null || true
systemctl --user daemon-reload
