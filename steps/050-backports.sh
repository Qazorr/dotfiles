register_step backports \
    --desc "Enable trixie-backports and refresh the package lists" \
    --group core --root

step_backports() {
    log "Ensuring trixie-backports is enabled"
    if ! grep -Rqs 'trixie-backports' /etc/apt/sources.list /etc/apt/sources.list.d/ 2>/dev/null; then
        echo "deb http://deb.debian.org/debian trixie-backports main" \
            | sudo tee /etc/apt/sources.list.d/trixie-backports.list >/dev/null
    fi
    # Backports mesa pulls in backports libelf/libdw; the rest of elfutils
    # (libdebuginfod via gdb, libelf-dev) must come from the same version.
    sudo tee /etc/apt/preferences.d/elfutils-from-backports >/dev/null <<'EOF'
Package: src:elfutils
Pin: release n=trixie-backports
Pin-Priority: 500
EOF
    apt_update
}
