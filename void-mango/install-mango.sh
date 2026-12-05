#!/bin/sh
# install-mango.sh: Void Linux setup for mangowc (Wayland), using doas or sudo
set -eu

# Use doas if present, otherwise sudo
if command -v doas >/dev/null 2>&1; then
    PRIV=doas
elif command -v sudo >/dev/null 2>&1; then
    PRIV=sudo
else
    echo "Neither doas nor sudo is installed. Install one first." >&2
    exit 1
fi

# Sync repository index and upgrade the system in one step
$PRIV xbps-install -Syu

PACKAGES="
Waybar
awww
brightnessctl
cairo-devel
dbus
elogind
fastfetch
font-awesome6
foot
fuzzel
grim
imv
intel-video-accel
mangowc
mesa-dri
nautilus
noto-fonts-cjk
pipewire
python3-devel
python3-pipx
slurp
upower
neovim
wireplumber
wl-clipboard
"

$PRIV xbps-install -y $PACKAGES

# Enable runit services by linking them into the service directory, skipping any already enabled
for svc in dbus elogind; do
    if [ ! -e "/var/service/$svc" ]; then
        $PRIV ln -s "/etc/sv/$svc" /var/service/
    fi
done

# Give your user access to the devices a Wayland session needs
$PRIV usermod -aG audio,video,input "$USER"

# Append the auto-start block to .bash_profile only once
PROFILE="$HOME/.bash_profile"
MARK="# >>> auto-start mango >>>"
if ! grep -qF "$MARK" "$PROFILE" 2>/dev/null; then
cat >> "$PROFILE" <<'EOF'

# >>> auto-start mango >>>
# Launch mango on the first virtual terminal (tty1) after login, unless already in Wayland
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "${XDG_VTNR:-}" = "1" ] && command -v mango >/dev/null 2>&1; then
    exec mango
fi
# <<< auto-start mango <<<
EOF
fi

echo "Done. Reboot with: $PRIV reboot"
