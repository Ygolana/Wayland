#!/bin/bash
# setup-sway.sh: post-install setup for Sway on a fresh Void Linux base install.
# Run as your normal user, not root. Works with either doas or sudo.

set -eu

info() { printf '\n==> %s\n' "$*"; }
die()  { printf 'Error: %s\n' "$*" >&2; exit 1; }

if [ "$(id -u)" -eq 0 ]; then
  die "Run this script as your normal user, not as root."
fi

find_privilege_tool() {
  if command -v doas >/dev/null 2>&1; then
    echo doas
  elif command -v sudo >/dev/null 2>&1; then
    echo sudo
  else
    echo "Neither doas nor sudo is installed. Install one as root first." >&2
    return 1
  fi
}

PRIV=$(find_privilege_tool) || exit 1
USER_NAME=$(id -un)

install_packages() {
  info "Installing packages"
  "$PRIV" xbps-install -Sy "$@"
}

enable_service() {
  local svc=$1
  [ -d "/etc/sv/$svc" ] || die "Service '$svc' not found in /etc/sv. Is its package installed?"
  if [ -e "/var/service/$svc" ]; then
    echo "$svc is already enabled"
  else
    info "Enabling $svc"
    "$PRIV" ln -s "/etc/sv/$svc" /var/service/
  fi
}

enable_nonfree_repo() {
  info "Enabling the nonfree repository"
  "$PRIV" xbps-install -Sy void-repo-nonfree
  "$PRIV" xbps-install -Suy
}

install_sway_environment() {
  install_packages \
    sway swaybg swaylock swayidle i3status wofi foot mako \
    grim slurp wl-clipboard upower\
    pipewire wireplumber brightnessctl \
    xorg-server-xwayland mesa-dri \
    xdg-user-dirs xdg-utils xdg-desktop-portal xdg-desktop-portal-wlr \
    hicolor-icon-theme font-awesome6 \
    noto-fonts-emoji noto-fonts-cjk noto-fonts-ttf
  info "Rebuilding font cache"
  fc-cache -f
}

install_network_and_session() {
  install_packages NetworkManager seatd dbus elogind
  enable_service NetworkManager
  enable_service seatd
  enable_service dbus
  enable_service elogind
  info "Adding $USER_NAME to the groups Sway and brightnessctl need"
  "$PRIV" usermod -aG _seatd,video,audio,input "$USER_NAME"
}

setup_pipewire() {
  info "Linking PipeWire and WirePlumber example configs"
  local dest="$HOME/.config/pipewire/pipewire.conf.d"
  mkdir -p "$dest"
  local f
  for f in \
    /usr/share/examples/wireplumber/10-wireplumber.conf \
    /usr/share/examples/pipewire/20-pipewire-pulse.conf; do
    if [ -f "$f" ]; then
      ln -sf "$f" "$dest/"
    else
      echo "Skipping missing file: $f"
    fi
  done
}

setup_user_dirs() {
  info "Creating user folders"
  xdg-user-dirs-update
}

setup_autostart() {
  info "Configuring Sway auto-start in ~/.bash_profile"
  local profile="$HOME/.bash_profile"
  local marker="# >>> auto-start sway >>>"
  if [ -f "$profile" ] && grep -qF "$marker" "$profile"; then
    echo "Auto-start is already configured"
    return
  fi
  cat >> "$profile" <<'EOF'

# >>> auto-start sway >>>
if [ -z "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty)" = "/dev/tty1" ]; then
  exec dbus-run-session sway
fi
# <<< auto-start sway <<<
EOF
}

finish() {
  info "Setup complete"
  echo "Reboot so the services and group membership take effect."
  read -r -p "Reboot now? [y/N] " answer
  case "$answer" in
    y|Y) "$PRIV" reboot ;;
    *)   echo "Reboot later with: $PRIV reboot" ;;
  esac
}

main() {
  enable_nonfree_repo
  install_sway_environment
  install_network_and_session
  setup_pipewire
  setup_user_dirs
  setup_autostart
  finish
}

main "$@"
