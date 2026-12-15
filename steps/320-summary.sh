register_step summary \
    --desc "Print what to do next" \
    --group core --always

step_summary() {
    cat <<'TXT'

Done. Next:

- Reboot. Group changes and zsh as login shell need a new session.
- At the greeter pick "Hyprland", not "Hyprland (uwsm-managed)".
  Ctrl+Alt+F2 gives a console if it fails.
- SUPER+SHIFT+M: hyprmoncfg. Arrange the monitors, press s and name the setup.
  hyprmoncfgd applies the matching profile on hotplug and lid changes.
  Profiles are per machine, in ~/.config/hyprmoncfg/profiles.
- WhatsApp and Teams colours: in Brave open brave://extensions, turn on
  Developer mode, Load unpacked, pick ~/.local/share/pwa-theme (once per profile).
- Keep the repo current:  dotfiles status, dotfiles sync, dotfiles update
TXT
}
