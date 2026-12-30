# Hyprland Wayland compositor: keybinds, autostart, and the surrounding
# waybar / mako / wofi / hypridle / hyprlock / hyprpaper / cliphist stack.
#
# Importing this is what turns the Hyprland home-manager config on for a
# host — also import modules/home/desktop-apps.nix (kitty/firefox/chromium/
# thunderbird) alongside it; that's a peer aspect, not pulled in
# transitively, so a host importing *both* hyprland and desktop (which also
# wants desktop-apps) doesn't hit a diamond import. System-level enablement
# (portal, polkit, PAM) lives in modules/nixos/hyprland.nix — this module is
# the user-facing half.
{...}: {
  flake.modules.homeManager.hyprland = {pkgs, ...}: {
    # ── Stylix theming targets ──────────────────────────────────────────
    # stylix.autoEnable is already true (see modules/home/desktop-apps.nix),
    # so these would enable themselves regardless — declared explicitly to
    # match this repo's convention (see stylix.targets.firefox/zellij/bat)
    # and to keep working if autoEnable is ever flipped off.
    # stylix.targets.hyprland also auto-enables stylix.targets.hyprland.hyprpaper
    # (and therefore services.hyprpaper) whenever stylix.image != null, which
    # is how the wallpaper actually gets set — see hosts/mochi-guest.nix for
    # the stylix.image assignment.
    stylix.targets.hyprland.enable = true;
    stylix.targets.waybar.enable = true;
    stylix.targets.mako.enable = true;
    stylix.targets.wofi.enable = true;
    stylix.targets.hyprlock.enable = true;

    wayland.windowManager.hyprland = {
      enable = true;

      # Hyprland itself is installed once, system-wide, by
      # modules/nixos/hyprland.nix (`programs.hyprland.enable`). Nulling these
      # out here avoids building/installing a second copy of Hyprland and the
      # portal via home-manager — this is the pairing the module's own option
      # docs recommend for exactly this NixOS + home-manager setup.
      package = null;
      portalPackage = null;

      # Hyprland 0.57 dropped hyprlang entirely and only reads hyprland.lua.
      configType = "lua";

      # Colors come from stylix.targets.hyprland, which merges its own
      # `settings.config` into this as a separate hl.config() call.
      settings.config = {
        general = {
          gaps_in = 4;
          gaps_out = 8;
          border_size = 2;
          layout = "dwindle";
          resize_on_border = true;
        };

        decoration = {
          rounding = 8;
          active_opacity = 1.0;
          inactive_opacity = 0.95;
          blur = {
            enabled = true;
            size = 4;
            passes = 2;
          };
        };

        animations.enabled = true;

        dwindle = {
          preserve_split = true;
        };

        input = {
          kb_layout = "us";
          follow_mouse = 1;
          sensitivity = 0;
          touchpad.natural_scroll = true;
        };
      };

      extraConfig = ''
        -- SUPER, not ALT: terminal apps (zellij) bind ALT combos, and
        -- Hyprland would swallow them.
        local mod = "SUPER"

        -- No hardware-specific monitor names; use the preferred mode.
        hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

        -- Matches Xcursor.size = 16 set for XWayland below.
        hl.env("XCURSOR_SIZE", "16")
        hl.env("HYPRCURSOR_SIZE", "16")

        hl.on("hyprland.start", function()
          -- waybar/hypridle/hyprpaper/cliphist start from systemd user units
          -- bound to hyprland-session.target; these two have none.
          hl.exec_cmd("mako")
          hl.exec_cmd("${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1")
        end)

        -- ── Animations ──────────────────────────────────────────────────
        hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1}, {0.32, 1} } })
        hl.animation({ leaf = "windows",    enabled = true, speed = 4, bezier = "easeOutQuint" })
        hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "easeOutQuint", style = "popin 80%" })
        hl.animation({ leaf = "border",     enabled = true, speed = 8, bezier = "default" })
        hl.animation({ leaf = "fade",       enabled = true, speed = 4, bezier = "default" })
        hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "easeOutQuint" })

        hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

        -- Float the GTK file-picker portal and the polkit agent instead of
        -- tiling them.
        hl.window_rule({ name = "float-portal", match = { class = "^(xdg-desktop-portal-gtk)$" }, float = true })
        hl.window_rule({ name = "float-polkit", match = { class = "^(Polkit-gnome-authentication-agent-1)$" }, float = true })
        hl.window_rule({ name = "float-pavucontrol", match = { class = "^(org.pulseaudio.pavucontrol)$" }, float = true })
        hl.window_rule({ name = "float-blueman", match = { class = "^(.blueman-manager-wrapped)$" }, float = true })

        -- ── Apps ────────────────────────────────────────────────────────
        hl.bind(mod .. " + Return", hl.dsp.exec_cmd("kitty"))
        hl.bind(mod .. " + R", hl.dsp.exec_cmd("wofi --show drun -i"))
        hl.bind(mod .. " + E", hl.dsp.exec_cmd("kitty -e yazi"))

        -- ── Window management ───────────────────────────────────────────
        hl.bind(mod .. " + C", hl.dsp.window.close())
        hl.bind(mod .. " + SHIFT + C", hl.dsp.window.kill())
        hl.bind(mod .. " + M", hl.dsp.exec_cmd("wlogout"))
        hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
        hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
        hl.bind(mod .. " + P", hl.dsp.window.pseudo())
        hl.bind(mod .. " + T", hl.dsp.layout("togglesplit"))

        -- ── Focus / window movement ─────────────────────────────────────
        -- Arrows and vim keys (h/j/k/l) both work.
        local dirs = { left = "h", down = "j", up = "k", right = "l" }
        for dir, vim in pairs(dirs) do
          for _, key in ipairs({ dir, vim }) do
            hl.bind(mod .. " + " .. key, hl.dsp.focus({ direction = dir }))
            hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ direction = dir }))
          end
        end

        -- ── Workspaces 1-9 ──────────────────────────────────────────────
        -- Bound by physical keycode (evdev 10-18 = number row 1-9 on any
        -- layout) so the binds are layout-independent.
        for i = 1, 9 do
          local key = "code:" .. (i + 9)
          hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = i }))
          hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
        end
        hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
        hl.bind(mod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

        -- ── Mouse move/resize ───────────────────────────────────────────
        hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
        hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

        -- ── Clipboard history (cliphist, see services.cliphist below) ───
        hl.bind(mod .. " + SHIFT + V", hl.dsp.exec_cmd("cliphist list | wofi --dmenu | cliphist decode | wl-copy"))

        -- ── Screenshots (grim + slurp; swappy to annotate, wl-copy to
        --    clipboard) ──────────────────────────────────────────────────
        hl.bind("Print", hl.dsp.exec_cmd("grim - | swappy -f -"))
        hl.bind(mod .. " + Print", hl.dsp.exec_cmd([[grim -g "$(slurp)" - | swappy -f -]]))
        hl.bind(mod .. " + SHIFT + Print", hl.dsp.exec_cmd([[grim -g "$(slurp)" - | wl-copy]]))

        -- ── Lock ────────────────────────────────────────────────────────
        hl.bind(mod .. " + Escape", hl.dsp.exec_cmd("hyprlock"))

        -- ── Media keys (work while locked; volume/brightness repeat) ────
        local held = { locked = true, repeating = true }
        hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), held)
        hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), held)
        hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), held)
        hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), held)
        hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 5%+"), held)
        hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), held)
        hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
        hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
        hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
        hl.bind("XF86AudioStop", hl.dsp.exec_cmd("playerctl stop"), { locked = true })
      '';
    };

    # ── DPI / cursor (4K monitor) ─────────────────────────────────────────
    xresources.properties = {
      "Xcursor.size" = 16;
      "Xft.dpi" = 172;
    };

    # ── Status bar ────────────────────────────────────────────────────────
    programs.waybar = {
      enable = true;
      systemd.enable = true; # Start/restart via Hyprland's own session
      # target instead of exec-once — consistent with hypridle/hyprpaper/
      # cliphist below.
      settings = {
        mainBar = {
          layer = "top";
          position = "top";
          height = 32;
          modules-left = ["hyprland/workspaces" "hyprland/window"];
          modules-center = ["clock"];
          modules-right = ["pulseaudio" "network" "tray"];

          "hyprland/workspaces" = {
            on-click = "activate";
          };
          clock = {
            format = "{:%H:%M  %a %d %b}";
            tooltip-format = "{:%Y-%m-%d %H:%M}";
          };
          pulseaudio = {
            format = "{icon} {volume}%";
            format-muted = "muted";
            format-icons = {
              default = ["" "" ""];
            };
            on-click = "pavucontrol";
            on-click-right = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
          };
          network = {
            format-wifi = "{essid} ({signalStrength}%)";
            format-ethernet = "eth";
            format-disconnected = "disconnected";
          };
          tray.spacing = 10;
        };
      };
    };

    # ── Notifications ─────────────────────────────────────────────────────
    # mako over the Hyprland-project's own agent stack for the same reason as
    # the polkit agent choice: it's small, dependency-light, and Wayland/
    # layer-shell native — no GTK4/libadwaita or Qt pull-in.
    services.mako = {
      enable = true;
      settings = {
        anchor = "top-right";
        default-timeout = 5000;
        border-radius = 8;
        border-size = 2;
        width = 320;
        margin = "10";
      };
    };

    # ── Idle / lock ────────────────────────────────────────────────────────
    services.hypridle = {
      enable = true;
      settings = {
        general = {
          lock_cmd = "pidof hyprlock || hyprlock";
          before_sleep_cmd = "loginctl lock-session";
          after_sleep_cmd = "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'";
        };
        listener = [
          {
            timeout = 300;
            on-timeout = "loginctl lock-session";
          }
          {
            timeout = 600;
            on-timeout = "hyprctl dispatch 'hl.dsp.dpms({ action = \"off\" })'";
            on-resume = "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'";
          }
          {
            timeout = 900;
            on-timeout = "systemctl suspend";
          }
        ];
      };
    };

    programs.hyprlock = {
      enable = true;
      settings.general = {
        disable_loading_bar = true;
        grace = 0;
        hide_cursor = true;
        # background / input-field colors come from stylix.targets.hyprlock.
      };
    };

    # ── Wallpaper ──────────────────────────────────────────────────────────
    # No explicit hyprpaper config here — stylix.targets.hyprland.hyprpaper
    # (enabled above) points services.hyprpaper straight at stylix.image, the
    # same wallpaper set for GNOME (see hosts/mochi-guest.nix).

    # ── App launcher ───────────────────────────────────────────────────────
    # ── Power menu (bound to $mod + M) ─────────────────────────────────────
    # No layout set: falls back to the package's lock/logout/suspend/
    # hibernate/reboot/shutdown layout.
    programs.wlogout.enable = true;

    # ── Bluetooth tray applet (daemon in modules/nixos/hyprland.nix) ───────
    services.blueman-applet.enable = true;

    # ── File manager ───────────────────────────────────────────────────────
    programs.yazi.enable = true;

    programs.wofi = {
      enable = true;
      settings = {
        width = 600;
        height = 400;
        location = "center";
        show = "drun";
        allow_images = true;
        prompt = "";
      };
    };

    # ── Clipboard ──────────────────────────────────────────────────────────
    services.cliphist.enable = true; # History (bound to $mod SHIFT, V above).
    home.packages = with pkgs; [
      wl-clipboard
      xclip

      # Screenshots
      grim
      slurp
      swappy

      # Audio mixer (waybar volume click)
      pavucontrol

      # Wi-Fi from the terminal
      iw

      # Media / brightness keys
      brightnessctl
      playerctl

      # Polkit auth agent (see modules/nixos/hyprland.nix for the reasoning)
      polkit_gnome
    ];
  };
}
