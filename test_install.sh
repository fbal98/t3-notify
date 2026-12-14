#!/bin/sh
set -eu
HOME=$(mktemp -d)
export HOME
trap 'rm -rf "$HOME"' EXIT
mkdir -p "$HOME/.t3/bin" "$HOME/bin"
export PATH="$HOME/bin:$PATH"
for tool in hyprctl omarchy-hyprland-session-locked; do
    ln -s /usr/bin/true "$HOME/bin/$tool"
done
printf '#!/bin/sh\n[ "$2" != "is-active" ]\n' > "$HOME/bin/systemctl-stub"
chmod +x "$HOME/bin/systemctl-stub"
mv -f "$HOME/bin/systemctl-stub" "$HOME/bin/systemctl"
printf '#!/bin/sh\necho "{\\"publishAgentActivity\\":$PUBLISH}"\n' > "$HOME/.t3/bin/t3"
chmod +x "$HOME/.t3/bin/t3"
if PUBLISH=false sh install.sh; then exit 1; fi
PUBLISH=true sh install.sh
test -x "$HOME/.local/lib/t3-notify/idle"
"$HOME/.local/bin/t3-notify" always-off
PUBLISH=true sh install.sh
sh uninstall.sh
test ! -L "$HOME/.local/bin/t3-notify"
test ! -e "$HOME/.config/systemd/user/t3-notify.service"
test "$(cat "$HOME/.config/t3-notify/mode")" = always-off
