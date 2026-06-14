# Firejail profile for Claude Code (AI coding assistant)
# Restricts filesystem access to project directories and tool config
# Allows network for API communication

# Filesystem restrictions
include /etc/firejail/disable-common.inc
include /etc/firejail/disable-devel.inc
include /etc/firejail/disable-exec.inc
include /etc/firejail/disable-interpreters.inc
include /etc/firejail/disable-programs.inc

# Whitelist necessary directories
whitelist ${HOME}/projects
whitelist ${HOME}/.config/claude
whitelist ${HOME}/.claude
whitelist ${HOME}/.cache/claude
whitelist ${HOME}/.local/bin/claude
include /etc/firejail/whitelist-common.inc
include /etc/firejail/whitelist-runuser-common.inc

# Allow read-only access to pass store for API keys
whitelist ${HOME}/.password-store
read-only ${HOME}/.password-store

# Allow git operations
whitelist ${HOME}/.gitconfig
whitelist ${HOME}/.config/git
noblacklist /usr/bin/git

# Read-only system files
read-only /etc/ssl
read-only /etc/ca-certificates
read-only /etc/resolv.conf
read-only /etc/hosts
read-only /usr/share

# Application-specific
noblacklist ${HOME}/.config/claude
noblacklist ${HOME}/.claude
noblacklist ${HOME}/.cache/claude
noblacklist ${HOME}/projects

# Deny access to sensitive data
blacklist ${HOME}/.ssh/id_*
blacklist ${HOME}/.gnupg/private-keys-v1.d
blacklist ${HOME}/Downloads
blacklist ${HOME}/Documents
blacklist ${HOME}/second-brain
blacklist ${HOME}/.config/hypr-setup

# Network — allow for API access
# No net restriction (needs outbound HTTPS)
ignore net

# Capabilities
caps.drop all
nonewprivs
noroot

# Security restrictions
seccomp
protocol unix,inet,inet6
shell none
disable-mnt

# No GUI needed
no3d
nosound

# D-Bus — minimal
dbus-user none
dbus-system none

# Terminal access
noblacklist /dev/pts
whitelist /dev/pts
