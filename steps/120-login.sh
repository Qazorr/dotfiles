register_step login \
    --desc "greetd + dms-greeter, the login screen that matches the lock screen" \
    --group desktop --root --needs hyprland duxrepo quickshell \
    --provides /etc/greetd/config.toml

# The login screen: dms-greeter with greeter/'s patches and settings, started
# by greetd through GREETER_LAUNCHER.
GREETER_SRC="$REPO/greeter"
GREETER_SHELL=/usr/local/share/dotfiles/greeter-shell
GREETER_UNIT=dotfiles-greeter-shell
GREETER_LAUNCHER=/usr/local/libexec/dotfiles/greeter
GREETER_HYPR=/etc/greetd/dotfiles-hypr.lua
GREETER_FONTS=/etc/greetd/dotfiles-fonts.conf

register_option login DOTFILES_SESSION_ENTRIES \
    --prompt "Which sessions should the login screen offer?" \
    --choices \
    "hyprland:Hyprland only - hides GNOME and the uwsm variant" \
    "all:Everything installed, GNOME included" \
    --default hyprland

# greetd's postinst aborts while display-manager.service points at gdm3. No
# --now: it would kill this session.
_login_free_display_manager() {
    local link=/etc/systemd/system/display-manager.service dm
    if [ -L "$link" ]; then
        dm="$(basename "$(readlink -f "$link")")"
        if [ "$dm" != greetd.service ]; then
            log "Disabling $dm, which owns display-manager.service and blocks greetd"
            sudo systemctl disable "$dm" >/dev/null 2>&1 || true
            sudo rm -f "$link"
        fi
    fi
    # Finish anything a previous failed run left half-configured, or apt
    # refuses to do anything else.
    sudo dpkg --configure -a >/dev/null 2>&1 || true
}

_login_ensure_greeter_user() {
    getent passwd greeter >/dev/null 2>&1 && return 0
    log "Creating the greeter user"
    sudo adduser --system --group --home /var/lib/greetd \
        --shell /usr/sbin/nologin --quiet greeter \
        || die "could not create the 'greeter' user"
}

SESSION_DIRS=(/usr/share/wayland-sessions /usr/share/xsessions)
SESSION_KEEP=hyprland.desktop
HIDDEN_SESSIONS=/usr/share/dotfiles/hidden-sessions

# The greeter ignores NoDisplay and Hidden; dpkg-divert moves the entries out
# without apt restoring them on upgrade.
_login_divert_session() {
    # Flattened: gnome.desktop exists in both dirs and would collide.
    local f="$1" flat
    flat="${f#/usr/share/}"
    flat="${flat//\//_}"
    dpkg-divert --list "$f" 2>/dev/null | grep -q . && return 0
    log "Hiding $(basename "$f") from the login screen"
    sudo dpkg-divert --add --rename --divert "$HIDDEN_SESSIONS/$flat" "$f" >/dev/null
}

_login_restore_session() {
    local f="$1"
    dpkg-divert --list "$f" 2>/dev/null | grep -q . || return 0
    log "Restoring $(basename "$f") to the login screen"
    sudo dpkg-divert --remove --rename "$f" >/dev/null
}

_login_prune_sessions() {
    local d f
    if [ "${DOTFILES_SESSION_ENTRIES:-hyprland}" = all ]; then
        while read -r f; do
            [ -n "$f" ] && _login_restore_session "$f"
        done < <(dpkg-divert --list | grep -F " $HIDDEN_SESSIONS/" | awk '{print $4}')
        return 0
    fi

    sudo mkdir -p "$HIDDEN_SESSIONS"
    for d in "${SESSION_DIRS[@]}"; do
        [ -d "$d" ] || continue
        for f in "$d"/*.desktop; do
            [ -e "$f" ] || continue
            [ "$(basename "$f")" = "$SESSION_KEEP" ] && continue
            _login_divert_session "$f"
        done
    done
}

# A getty on the greeter's VT takes the console back and kills the compositor.
# dms-greeter uses vt = 1, which Debian's unit leaves unguarded.
_login_secure_vt() {
    local vt
    vt="$(sed -n 's/^[[:space:]]*vt[[:space:]]*=[[:space:]]*\([0-9][0-9]*\).*/\1/p' /etc/greetd/config.toml 2>/dev/null | head -1 || true)"
    if [ -z "$vt" ]; then
        warn "greetd has no fixed vt — can't tell which console to keep clear"
        return 0
    fi
    if systemctl show greetd.service -p Conflicts 2>/dev/null | grep -q "getty@tty$vt\.service"; then
        log "greetd already owns VT $vt"
        return 0
    fi

    log "Giving greetd sole use of VT $vt"
    sudo mkdir -p /etc/systemd/system/greetd.service.d
    printf '[Unit]\nAfter=getty@tty%s.service\nConflicts=getty@tty%s.service\n' "$vt" "$vt" \
        | sudo tee /etc/systemd/system/greetd.service.d/vt.conf >/dev/null
    sudo systemctl disable "getty@tty$vt.service" >/dev/null 2>&1 || true
    sudo systemctl mask "getty@tty$vt.service" "autovt@tty$vt.service" >/dev/null 2>&1 || true
    sudo systemctl daemon-reload
}

# With the lid closed at power-on, nvidia-drm can spend ~15s more probing the
# monitors behind a dock, and a greeter that starts before /dev/dri/card0
# exists has no GPU to start on: the screens stay black until the lid opens.
# udevadm gives up after 60s, and the leading - lets greetd start regardless.
_login_wait_for_gpu() {
    local dropin=/etc/systemd/system/greetd.service.d/wait-gpu.conf
    local want
    want="$(printf '%s\n' \
        '# Written by dotfiles steps/120-login.sh: wait for the GPU before the greeter.' \
        '[Service]' \
        'ExecStartPre=-/usr/bin/udevadm wait --settle --timeout=60 /dev/dri/card0')"
    [ "$(cat "$dropin" 2>/dev/null)" = "$want" ] && return 0
    log "Making greetd wait for the GPU's display device"
    sudo mkdir -p "${dropin%/*}"
    printf '%s\n' "$want" | sudo tee "$dropin" >/dev/null
    sudo systemctl daemon-reload
}

_login_dms() {
    log "Installing greetd + dux-greeter"
    if ! apt_install dux-greeter; then
        # OBS rebuilds the .deb under the same version; an index older than the
        # rebuild fails the size/hash check, and a refresh fixes it.
        warn "dux-greeter wouldn't download — refreshing the package index and retrying once"
        apt_update
        apt_install dux-greeter
    fi
    _login_ensure_greeter_user

    log "Enabling dms-greeter in greetd"
    dms-greeter enable -y
    dms-greeter sync -y >/dev/null 2>&1 \
        || warn "dms-greeter sync failed — the greeter works, it just won't match your theme. Re-run 'dms-greeter sync' once DMS is set up."
}

_login_greeter_shell() {
    local unit
    log "Building the patched greeter UI"
    sudo "$GREETER_SRC/install.sh" "$USER"
    for unit in "$GREETER_UNIT.path" "$GREETER_UNIT.service"; do
        render_to "/etc/systemd/system/$unit" "$GREETER_SRC/systemd/$unit" \
            REPO="$REPO" USER="$USER"
    done
    sudo systemctl daemon-reload
    sudo systemctl enable --now "$GREETER_UNIT.path" >/dev/null
}

_login_greeter_files() {
    render_to "$GREETER_FONTS" "$GREETER_SRC/fonts.conf" HOME="$HOME"
    render_to "$GREETER_HYPR" "$GREETER_SRC/hyprland.lua" HOME="$HOME"
    sudo install -d "${GREETER_LAUNCHER%/*}"
    render_to "$GREETER_LAUNCHER" "$GREETER_SRC/launcher.sh" \
        FONTS="$GREETER_FONTS" SHELL_DIR="$GREETER_SHELL" HYPR="$GREETER_HYPR"
    sudo chmod 755 "$GREETER_LAUNCHER"
    sudo sed -i "s|^command = \"/usr/bin/dms-greeter |command = \"$GREETER_LAUNCHER |" /etc/greetd/config.toml
}

step_login() {
    _login_free_display_manager

    _login_dms
    _login_greeter_shell
    _login_greeter_files

    log "Adding the greeter user to video/render/input"
    sudo usermod -aG video,render,input greeter

    _login_prune_sessions
    _login_secure_vt
    _login_wait_for_gpu
    sudo systemctl set-default graphical.target >/dev/null
    sudo systemctl enable greetd.service >/dev/null

    log "greetd is enabled; the greeter comes up on the next reboot"
}
