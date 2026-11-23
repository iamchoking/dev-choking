#!/usr/bin/env bash
set -euo pipefail

update=true
case $#:${1:-} in
    1:-h|1:--help)
        echo 'Usage: bash scripts/flameshot.sh [--skip-update]'
        echo 'Install Flameshot and assign Super+Shift+S in your Ubuntu GNOME session.'
        echo 'Use --skip-update to install from the existing APT index.'
        exit 0 ;;
    1:--skip-update) update=false ;;
    0:) ;;
    *) echo 'Usage: bash scripts/flameshot.sh [--skip-update]' >&2; exit 1 ;;
esac

# shellcheck source=/etc/os-release
source /etc/os-release
desktop=${XDG_CURRENT_DESKTOP:-}
if [[ $EUID -eq 0 || $ID != ubuntu || ${desktop^^} != *GNOME* || -z ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then
    echo 'Run this script as your normal user from an Ubuntu GNOME terminal.' >&2
    exit 1
fi

packages=(flameshot python3-gi)
case ${XDG_SESSION_TYPE:-} in
    x11) ;;
    wayland) packages+=(qtwayland5 xdg-desktop-portal-gnome) ;;
    *) echo 'Run this script from an X11 or Wayland desktop session.' >&2; exit 1 ;;
esac

missing=()
for package in "${packages[@]}"; do
    if [[ $(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null) != installed ]]; then
        missing+=("$package")
    fi
done
if ((${#missing[@]})); then
    if $update; then
        sudo apt-get update
    fi
    sudo apt-get install -y "${missing[@]}"
fi

/usr/bin/python3 - <<'PY'
import os
import re

from gi.repository import Gio, GLib

shortcut = '<Shift><Super>s'
command = '/usr/bin/flameshot gui'
wayland_command = f"sh -c 'QT_QPA_PLATFORM=wayland {command}'"
launch_command = wayland_command if os.environ['XDG_SESSION_TYPE'] == 'wayland' else command
known_commands = {
    command, 'flameshot gui', wayland_command,
    'sh -c "QT_QPA_PLATFORM=wayland flameshot gui"',
}

media_schema = 'org.gnome.settings-daemon.plugins.media-keys'
list_key = 'custom-keybindings'
screenshot_key = 'show-screenshot-ui'
new_path = '/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/dev-choking-flameshot/'


def is_screenshot_shortcut(binding):
    return re.fullmatch(r'(<shift><(super|mod4)>|<(super|mod4)><shift>)s', binding, re.IGNORECASE)


shell = Gio.Settings.new('org.gnome.shell.keybindings')
media = Gio.Settings.new(media_schema)
paths = media.get_strv(list_key)
existing = None
for path in paths:
    entry = Gio.Settings.new_with_path(f'{media_schema}.custom-keybinding', path)
    if is_screenshot_shortcut(entry.get_string('binding')):
        if existing is not None or entry.get_string('command') not in known_commands:
            name = entry.get_string('name') or path
            raise SystemExit(f'Super+Shift+S is already assigned to {name}. Change it in GNOME Keyboard settings first.')
        existing = entry

changes = []
if existing is None:
    if new_path in paths:
        raise SystemExit('The dev-choking Flameshot shortcut already uses a different key in GNOME Keyboard settings.')
    entry = Gio.Settings.new_with_path(f'{media_schema}.custom-keybinding', new_path)
    changes.extend([
        (entry, 'name', GLib.Variant('s', 'Flameshot')),
        (entry, 'command', GLib.Variant('s', launch_command)),
        (entry, 'binding', GLib.Variant('s', shortcut)),
        (media, list_key, GLib.Variant('as', [*paths, new_path])),
    ])
elif existing.get_string('command') != launch_command:
    changes.append((existing, 'command', GLib.Variant('s', launch_command)))

shell_bindings = shell.get_strv(screenshot_key)
remaining = [binding for binding in shell_bindings if not is_screenshot_shortcut(binding)]
if remaining != shell_bindings:
    changes.append((shell, screenshot_key, GLib.Variant('as', remaining)))

for settings, key, _ in changes:
    if not settings.is_writable(key):
        raise SystemExit(f'GNOME setting is locked: {key}')
for settings, key, value in changes:
    if not settings.set_value(key, value):
        raise SystemExit(f'Could not set GNOME setting: {key}')
Gio.Settings.sync()
for settings, key, value in changes:
    if settings.get_value(key) != value:
        raise SystemExit(f'Could not save GNOME setting: {key}')

print('Super+Shift+S opens Flameshot. Ctrl+C copies your annotated capture. Ctrl+S saves it.')
PY
