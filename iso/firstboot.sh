#!/bin/bash
# Installed as /usr/local/sbin/dotfiles-firstboot by late.sh, run as root by
# dotfiles-firstboot.service on every boot until bootstrap.sh has succeeded.
set -u

CONF=/etc/dotfiles-firstboot.conf
# shellcheck source=/dev/null
. "$CONF"

user="$(getent passwd 1000 | cut -d: -f1)"
sudoers=/etc/sudoers.d/dotfiles-firstboot

say() { printf '\n\033[1;35m[dotfiles]\033[0m %s\n' "$*"; }

cleanup() {
    rm -f "$sudoers"
    loginctl disable-linger "$user" 2>/dev/null
}
trap cleanup EXIT

say "Finishing the install. This takes 15-20 minutes and reboots when it is done."

for _ in $(seq 60); do
    getent hosts deb.debian.org >/dev/null 2>&1 && break
    sleep 2
done

# bootstrap.sh runs as the user and calls sudo itself.
printf '%s ALL=(ALL) NOPASSWD:ALL\n' "$user" >"$sudoers"
chmod 0440 "$sudoers"

# A user manager, for the steps that call systemctl --user.
loginctl enable-linger "$user"
for _ in $(seq 20); do
    [ -S "/run/user/1000/bus" ] && break
    sleep 0.5
done

as_user() {
    runuser -l "$user" -c "export TERM=linux XDG_RUNTIME_DIR=/run/user/1000 \
        DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus GIT_TERMINAL_PROMPT=0; $*" </dev/null
}

# An old ISO still installs the current repo.
as_user "git -C ~/dotfiles pull --ff-only --quiet" \
    || say "couldn't update ~/dotfiles — installing the version on the ISO"

nvidia_gpu() {
    local dev
    for dev in /sys/bus/pci/devices/*; do
        [ "$(cat "$dev/vendor")" = 0x10de ] && [[ "$(cat "$dev/class")" == 0x03* ]] && return 0
    done
    return 1
}

# whiptail answers on stderr. A timeout keeps the preselected answer.
ask() {
    local out rc
    out="$(TERM=linux timeout 300 whiptail --backtitle "dotfiles first boot" "$@" 3>&1 1>/dev/tty1 2>&3 </dev/tty1)"
    rc=$?
    printf '\033c' >/dev/tty1
    [ "$rc" = 0 ] && printf '%s' "$out"
    return "$rc"
}

menu() {
    local choice items=() name desc on picked
    choice="$(ask --title "Profile" --default-item "$PROFILE" \
        --menu "What to install. The menu goes ahead on its own after 5 minutes." 14 72 4 \
        full "Everything: desktop, apps, dev tools, personal" \
        desktop "Hyprland + DMS only" \
        dev "Shell, apps and dev tools, no desktop" \
        cli "Shell tools only")" && PROFILE="$choice"

    local width
    width="$(stty size </dev/tty1 | cut -d' ' -f2)"
    width=$((width > 100 ? 96 : width - 4))
    while IFS=$'\t' read -r name desc; do
        # The console font has no em dash; long lines would spill past the box.
        desc="${desc//—/-}"
        desc="${desc:0:$((width - 24))}"
        on=OFF
        [[ " $STEPS " == *" $name "* ]] && on=ON
        [ "$name" = nvidia ] && nvidia_gpu && on=ON
        items+=("$name" "$desc" "$on")
    done < <(as_user "cd ~/dotfiles && ./bootstrap.sh --opt-in")
    [ ${#items[@]} -gt 0 ] || return 0
    if picked="$(ask --title "Opt-in steps" --separate-output \
        --checklist "On top of the profile. Space toggles, Enter confirms." 16 "$width" 6 "${items[@]}")"; then
        STEPS="$(printf '%s' "$picked" | tr '\n' ' ')"
    else
        STEPS="$(for ((i = 0; i < ${#items[@]}; i += 3)); do
            [ "${items[i + 2]}" = ON ] && printf '%s ' "${items[i]}"
        done)"
    fi
}

if [ "${MENU:-no}" = yes ] && command -v whiptail >/dev/null; then
    menu
    # Asked once: a retry after a failed run goes straight to bootstrap.
    sed -i -e '/^\(PROFILE\|STEPS\|MENU\)=/d' "$CONF"
    printf 'PROFILE=%q\nSTEPS=%q\nMENU=no\n' "$PROFILE" "$STEPS" >>"$CONF"
    say "Installing profile '$PROFILE'${STEPS:+ with: $STEPS}"
fi

# shellcheck disable=SC2153  # PROFILE and STEPS come from $CONF
as_user "cd ~/dotfiles && ./bootstrap.sh --yes --profile $PROFILE $STEPS"
rc=$?

if [ "$rc" != "0" ]; then
    say "bootstrap.sh failed (exit $rc). It runs again on the next boot, and picks up where it stopped."
    say "Or log in and run ~/dotfiles/bootstrap.sh yourself. To stop the retries: sudo rm $CONF"
    exit "$rc"
fi

rm -f "$CONF"
systemctl disable dotfiles-firstboot.service >/dev/null 2>&1
# Before the reboot, or logind drops the disable-linger and PipeWire starts at
# boot without the sound card.
cleanup
trap - EXIT
say "Done. Rebooting in 10 seconds."
sleep 10
systemctl --no-block reboot
