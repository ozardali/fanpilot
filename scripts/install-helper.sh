#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

DEST=/usr/local/libexec/fanpilot-helper
RULE=/etc/sudoers.d/fanpilot

[ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }
USER_NAME=${SUDO_USER:?Run through sudo from your own account}

if [ "${1:-}" = uninstall ]; then
    [ -x "$DEST" ] && "$DEST" auto || true
    rm -f "$DEST" "$RULE"
    echo "Removed helper and sudoers rule."
    exit 0
fi

[ -f build/fanpilot-helper ] || { echo "Run ./scripts/build-app.sh first."; exit 1; }

# Root-owned and not writable by the user, so the sudoers rule can't be abused.
mkdir -p /usr/local/libexec
install -o root -g wheel -m 755 build/fanpilot-helper "$DEST"

TMP=$(mktemp)
echo "$USER_NAME ALL=(root) NOPASSWD: $DEST" > "$TMP"
visudo -cf "$TMP" >/dev/null
install -o root -g wheel -m 440 "$TMP" "$RULE"
rm -f "$TMP"

echo "Installed $DEST and $RULE for $USER_NAME."
