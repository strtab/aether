hl.on("hyprland.start", function()
  -- Core components
  hl.exec_cmd("qs -c $qsConfig")
  hl.exec_cmd("dbus-update-activation-environment --all")
  hl.exec_cmd("sleep 1 && dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP") -- Some fix idk

  -- Keyring
  hl.exec_cmd("sleep 0.2 && gnome-keyring-daemon --start --components=secrets --daemonize")

  -- Clipboard history
	hl.exec_cmd( "sleep 0.5 && wl-paste --type text --watch bash -c 'cliphist store && qs -c $qsConfig ipc call cliphistService update'")
	hl.exec_cmd( "sleep 0.6 && wl-paste --type image --watch bash -c 'cliphist store && qs -c $qsConfig ipc call cliphistService update'")

  -- Geolocation
  hl.exec_cmd("sleep 1.5 && $HOME/.config/hypr/hyprland/scripts/start_geoclue_agent.sh")

  -- Audio
  hl.exec_cmd("easyeffects --hide-window --service-mode")
end)
