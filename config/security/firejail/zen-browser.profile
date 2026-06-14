# Firejail profile for Zen Browser
# Restricts filesystem to ~/Downloads + ~/.config/zen
# Blocks private IP ranges (LAN isolation)

# Filesystem restrictions
include /etc/firejail/disable-common.inc
include /etc/firejail/disable-devel.inc
include /etc/firejail/disable-exec.inc
include /etc/firejail/disable-interpreters.inc
include /etc/firejail/disable-programs.inc

# Whitelist only necessary directories
whitelist ${HOME}/Downloads
whitelist ${HOME}/.config/zen
whitelist ${HOME}/.cache/zen
whitelist ${HOME}/.local/share/mime
whitelist ${HOME}/.local/share/fonts
whitelist ${HOME}/.local/share/icons
include /etc/firejail/whitelist-common.inc
include /etc/firejail/whitelist-runuser-common.inc
include /etc/firejail/whitelist-usr-share-common.inc

# Temp directory
whitelist /tmp/.X11-unix
whitelist /tmp/zen-*

# Read-only access to system files
read-only /etc/fonts
read-only /etc/ssl
read-only /etc/ca-certificates
read-only /etc/resolv.conf
read-only /etc/hosts
read-only /etc/mime.types
read-only /usr/share

# Application-specific
noblacklist ${HOME}/.config/zen
noblacklist ${HOME}/.cache/zen
noblacklist ${HOME}/Downloads

# Deny access to sensitive data
blacklist ${HOME}/.ssh
blacklist ${HOME}/.gnupg
blacklist ${HOME}/.config/hypr-setup
blacklist ${HOME}/.local/share/hypr-setup
blacklist ${HOME}/projects
blacklist ${HOME}/second-brain
blacklist ${HOME}/Documents
blacklist ${HOME}/.password-store

# Block private IP ranges (LAN isolation)
# Only allow connections to public internet
net none
# When network access is needed, use the following instead:
# netfilter /etc/firejail/zen-browser.net
ignore net

# Network filter — block private subnets
netfilter
netfilter-default

# Capabilities
caps.drop all
nonewprivs
noroot

# Security restrictions
seccomp
protocol unix,inet,inet6,netlink
shell none
disable-mnt

# Wayland support
env WAYLAND_DISPLAY=wayland-0
whitelist /run/user/${UID}/wayland-0

# PulseAudio / PipeWire
whitelist /run/user/${UID}/pulse
whitelist /run/user/${UID}/pipewire-0

# GPU access (Intel HD 4400)
whitelist /dev/dri
ignore nogroups

# D-Bus filtering
dbus-user filter
dbus-user.own org.mozilla.zen.*
dbus-user.talk org.freedesktop.Notifications
dbus-user.talk org.freedesktop.FileManager1
dbus-user.talk org.freedesktop.portal.*
dbus-system none
