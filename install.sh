#!/bin/sh
set -eu
cd "$(dirname "$0")"
dir="$HOME/.local/lib/t3-notify"
bin="$HOME/.local/bin/t3-notify"
units="$HOME/.config/systemd/user"
for tool in python3 cc wayland-scanner omarchy-hyprland-session-locked hyprctl jq systemctl; do
    command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done
if [ -e "$bin" ] || [ -L "$bin" ]; then
    [ "$(readlink "$bin")" = "$dir/t3-notify" ] || { echo "Existing command at $bin" >&2; exit 1; }
fi
"$HOME/.t3/bin/t3" connect publish --help >/dev/null
if ! systemctl --user is-active --quiet t3-notify.service; then
    "$HOME/.t3/bin/t3" connect status --json | jq -e '.publishAgentActivity == true' >/dev/null ||
        { echo "Enable Publish agent activity in T3 Connect first." >&2; exit 1; }
fi
sh build.sh
mkdir -p "$dir" "$HOME/.local/bin" "$units"
for file in idle t3-notify; do
    install -m755 "$file" "$dir/$file.new"
    mv "$dir/$file.new" "$dir/$file"
done
ln -sfn "$dir/t3-notify" "$bin"
install -m644 t3-notify.service "$units/"
systemctl --user daemon-reload
systemctl --user enable t3-notify.service
systemctl --user restart t3-notify.service
