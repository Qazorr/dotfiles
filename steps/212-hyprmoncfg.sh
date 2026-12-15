HYPRMONCFG_VERSION=1.30.5
HYPRMONCFG_SHA256=a83bdd765d21f9c622a4a9d13779f50972b13218cd2ea5175367116af63687be

register_step hyprmoncfg \
    --desc "hyprmoncfg: monitor layout editor and per-setup profile daemon" \
    --group desktop --needs prereqs \
    --provides "$HOME/.local/bin/hyprmoncfg" "$HOME/.local/bin/hyprmoncfgd"

# Profiles are per machine (~/.config/hyprmoncfg, not in this repo); hyprland.lua
# loads the file hyprmoncfg generates from the active one last. hyprmoncfgd has
# no [Install]: autostart.lua starts it with each Hyprland session, so it never
# runs without a compositor to talk to.
step_hyprmoncfg() {
    local bin="$HOME/.local/bin"
    if [ -x "$bin/hyprmoncfg" ] && [ -x "$bin/hyprmoncfgd" ] \
        && "$bin/hyprmoncfg" version 2>/dev/null | grep -qE "^hyprmoncfg v?${HYPRMONCFG_VERSION//./\\.}( |$)"; then
        log "hyprmoncfg $HYPRMONCFG_VERSION already installed, skipping"
        return 0
    fi

    log "Installing hyprmoncfg $HYPRMONCFG_VERSION"
    local tmp asset="hyprmoncfg_${HYPRMONCFG_VERSION}_linux_amd64.tar.gz"
    scratch_dir tmp
    curl -fsSL -o "$tmp/$asset" \
        "https://github.com/crmne/hyprmoncfg/releases/download/v$HYPRMONCFG_VERSION/$asset"
    echo "$HYPRMONCFG_SHA256  $tmp/$asset" | sha256sum -c --quiet \
        || die "hyprmoncfg $HYPRMONCFG_VERSION: checksum mismatch"
    tar xzf "$tmp/$asset" -C "$tmp" hyprmoncfg hyprmoncfgd
    mkdir -p "$bin"
    install -m755 "$tmp/hyprmoncfg" "$tmp/hyprmoncfgd" "$bin/"
}
