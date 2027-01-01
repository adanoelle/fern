# modules/user-ada-work.nix — user ada, ORNL work-laptop layer
#
# Standalone-home layer for the Ubuntu work laptop: the full niri +
# garden desktop plus the dev toolchain, on top of the base ada aspect.
# Deliberately NOT ada-desktop — DAW and gaming don't belong on a work
# machine. garden.shell is included explicitly: on fern the
# garden QML/tooling arrives by other means, but a standalone home has
# to pull the whole bundle itself.
#
# Attached below via den.aspects.ada.provides."LAP155464", which
# den's mutual-provider routes into the standalone home (see
# ctx.home.includes in modules/dendritic.nix and the den.homes entry in
# modules/hosts.nix).
{ den, garden, ... }:
{
  den.aspects.ada-work = {
    includes = [
      den.aspects.ada-dev
      den.aspects.niri-standalone
      # Mod+Z: one centred window on the wallpaper
      den.aspects.zen-mode
      den.aspects.ubuntu-desktop
      den.aspects.docker-rootless
      garden.shell
      den.aspects.fonts
      den.aspects.imv
      den.aspects.pdf
      den.aspects.obsidian
      den.aspects.teams
      # Plugins and synths used to arrive here through the cli bundle;
      # kept so this host is unchanged by the audio split. Drop when the
      # work-machine setup is revisited.
      den.aspects.audio-tools
      # Game-development libraries and tools used to arrive through the
      # devtools bundle; kept so this host is unchanged now that gamedev
      # is opt-in per host.
      den.aspects.gamedev
      # Browsers: Zen is the daily driver; Chrome (system apt package,
      # isolated profile) is for the REPD enclave portal only.
      den.aspects.zen
      den.aspects.repd-chrome
      # Mail: Thunderbird against the ORNL Exchange Online mailbox via
      # the Microsoft Graph API. Work-laptop only for now.
      den.aspects.thunderbird
      # Data: DuckDB + dpeek + harlequin for inspecting the research
      # group's Parquet files and small datastores outside any project env,
      # psql for its Postgres databases, and rc for its S3 object stores
      # (connections and keys kept off-repo).
      den.aspects.duckdb
      den.aspects.postgres
      den.aspects.rustfs
      # theodolite, the group's geocoder: where its data lives.
      den.aspects.theodolite
      # Sargent's "Nonchaloir (Repose)" behind the niri session.
      den.aspects.wallpaper
      # The chrome key pointer.
      den.aspects.cursor
      # File dialogs and other GTK applications follow the palette.
      den.aspects.gtk-theme
      # A board of reference images on Mod+I.
      den.aspects.reference-board
      # Pick a colour from the screen on Mod+P.
      den.aspects.color-picker
      # The Garden collection app on Mod+C.
      den.aspects.garden-app
      # Short screen clips to share (Kooha).
      den.aspects.screen-recorder
    ];

    homeManager =
      {
        pkgs,
        lib,
        config,
        ...
      }:
      let
        # The laptop's channels, in order: Mod+<key> goes to the channel
        # and Mod+Shift+<key> sends the focused window there. An app
        # listed under a channel always opens on it (a window rule;
        # windows can still be moved away), and going to the channel
        # while it's empty starts each of its apps that has a `run`
        # command and no window anywhere yet (garden-channel below).
        # Terminals aren't pinned: they open wherever you are. 1-5 match
        # fern's shared channels; zen (Mod+0, first) and laptop (Mod+6,
        # the panel) are set up separately below.
        channels = [
          {
            key = "1";
            name = "studio";
          }
          {
            key = "2";
            name = "research";
          }
          {
            key = "3";
            name = "writing";
            apps = [
              {
                app-id = "^obsidian$";
                run = [ "obsidian" ];
              }
              {
                app-id = "^Zotero$";
                run = [ "zotero" ];
              }
            ];
          }
          {
            key = "4";
            name = "music";
          }
          {
            key = "5";
            name = "system";
            apps = [
              {
                app-id = "^kitty$";
                title = "^btop";
                run = [
                  "kitty"
                  "-e"
                  "btop"
                ];
              }
            ];
          }
          {
            key = "7";
            name = "browser";
            apps = [
              {
                app-id = "^zen(-twilight|-beta)?$";
                run = [ "zen-twilight" ];
              }
              # REPD needs the VPN and the enclave login: pinned, never
              # started on its own.
              { app-id = "^repd-chrome$"; }
              { app-id = "^(google-chrome|Google-chrome)$"; }
              { app-id = "^chromium(-browser)?$"; }
              { app-id = "^firefox$"; }
            ];
          }
          {
            key = "8";
            name = "comms";
            apps = [
              {
                app-id = "^teams-for-linux$";
                run = [ "teams-for-linux" ];
              }
              {
                app-id = "^thunderbird$";
                run = [ "thunderbird" ];
              }
            ];
          }
        ];
        startsApps = c: lib.any (a: a ? run) (c.apps or [ ]);
        ultrawide = "LG Electronics LG ULTRAWIDE 602RMJF9M948";

        # Go to a channel; if it's empty, start its apps that aren't
        # running anywhere (each opens on the channel through its pin).
        # An app already running elsewhere (moved away, or in zen) is
        # left where it is rather than started twice.
        garden-channel = pkgs.writeShellApplication {
          name = "garden-channel";
          runtimeInputs = [
            config.programs.niri.package
            pkgs.jq
            pkgs.coreutils
          ];
          text = ''
            name="$1"
            table=${pkgs.writeText "garden-channels.json" (builtins.toJSON channels)}
            niri msg action focus-workspace "$name"
            empty=$(niri msg -j workspaces | jq --arg n "$name" '.[] | select(.name == $n) | .active_window_id == null')
            [ "$empty" = true ] || exit 0

            # A second press before the app's window appears shouldn't
            # start it again.
            stamp="''${XDG_RUNTIME_DIR:-/tmp}/garden-channel-$name"
            if [ -f "$stamp" ] && [ $(($(date +%s) - $(stat -c %Y "$stamp"))) -lt 10 ]; then
              exit 0
            fi
            touch "$stamp"

            windows=$(niri msg -j windows)
            jq -c --arg n "$name" '.[] | select(.name == $n) | .apps // [] | .[] | select(.run != null)' "$table" |
              while read -r app; do
                running=$(jq --argjson a "$app" \
                  'any(.[]; (.app_id // "" | test($a."app-id")) and ($a.title == null or (.title // "" | test($a.title))))' \
                  <<<"$windows")
                [ "$running" = true ] && continue
                mapfile -t cmd < <(jq -r '.run[]' <<<"$app")
                niri msg action spawn -- "''${cmd[@]}"
              done
          '';
        };

        # Used by garden-undock to refit the zen pane when the output changes.
        inherit
          (import ./desktop/_zen-mode.nix {
            inherit pkgs;
            niri = config.programs.niri.package;
            inherit (config.programs.niri.settings.layout) gaps;
          })
          niri-zen-fit
          ;

        # Undocking: niri moves the ultrawide's channels back to the
        # panel, but focus stays on the panel's own "laptop" workspace
        # (usually empty) and the channels land after it, so Mod+1 and
        # friends point at the wrong slots. When the last external output
        # goes away, put "laptop" back after the named channels and
        # refocus the channel that was showing on the ultrawide (zen
        # included). niri doesn't keep workspace order when they move
        # between outputs, so the channels are also put back in order
        # (zen first, then the table above) on every dock and undock,
        # and at service start. niri's event stream has no output
        # events, so watch which outputs the workspaces sit on.
        garden-undock = pkgs.writeShellApplication {
          name = "garden-undock";
          runtimeInputs = [
            config.programs.niri.package
            pkgs.jq
            pkgs.coreutils
            niri-zen-fit
          ];
          text = ''
            panel=eDP-1
            docked=false
            last=studio
            reorder() {
              local i=1 name
              for name in ${lib.escapeShellArgs ([ "zen" ] ++ map (c: c.name) channels)}; do
                niri msg action move-workspace-to-index --reference "$name" "$i" || true
                i=$((i + 1))
              done
            }
            niri msg -j event-stream \
              | jq --unbuffered -r 'keys[0] | select(. == "WorkspacesChanged" or . == "WorkspaceActivated")' \
              | while read -r _; do
                  ws=$(niri msg -j workspaces) || continue
                  external=$(jq -r --arg p "$panel" '[.[] | select(.output != null and .output != $p)] | length' <<<"$ws")
                  if [ "$external" -gt 0 ]; then
                    if [ "$docked" = false ]; then
                      # Just docked (or service start): the channels are
                      # back on the ultrawide; put them in order and size
                      # the zen pane for it.
                      reorder
                      sleep 0.3
                      niri-zen-fit || true
                    fi
                    docked=true
                    active=$(jq -r --arg p "$panel" 'first(.[] | select(.output != $p and .is_active and .name != null) | .name) // empty' <<<"$ws")
                    if [ -n "$active" ]; then last=$active; fi
                  elif [ "$docked" = true ]; then
                    docked=false
                    named=$(jq --arg p "$panel" '[.[] | select(.output == $p and .name != null)] | length' <<<"$ws")
                    reorder
                    niri msg action move-workspace-to-index --reference laptop "$named" || true
                    niri msg action focus-workspace "$last" || true
                    # Zen moved to the panel: shrink its pane to fit.
                    sleep 0.3
                    niri-zen-fit || true
                  fi
                done
          '';
        };

        olcfSshDefaults = {
          User = "adanoelle";
          ControlMaster = "no";
          PreferredAuthentications = "keyboard-interactive,password";
          ServerAliveInterval = "300";
          ServerAliveCountMax = "3";
          SetEnv = {
            TERM = "xterm-256color";
          };
        };
      in
      {
        # Frozen at the release this home was first activated with. NEVER
        # bump this: it gates stateful migrations, not features.
        home.stateVersion = "25.11";

        # Laptop panel brightness. The shared niri aspect binds ddcutil
        # (DDC/CI, external monitors only); on a laptop the internal
        # panel needs sysfs backlight via brightnessctl instead.
        # ddcutil remains available for docked external monitors.
        home.packages = [
          pkgs.brightnessctl
          pkgs.pandoc
          pkgs.glow
          pkgs.zotero
          # Painting; its windows follow the palette through gtk-theme.
          pkgs.krita
        ];

        # Desk layout: the LG ultrawide on the dock sits behind and above
        # the laptop, so stack them vertically with the laptop panel
        # centred under the monitor (x = (3440 - 1920) / 2). Without this
        # niri appends new outputs to the right at (1920, 0); the two
        # screens then share only the top 1200 px of one vertical edge
        # and the cursor gets trapped on the ultrawide.
        # The monitor is matched by make/model/serial, not "DP-2": dock
        # connector names change between docks and ports.
        # Lid-closed docking needs nothing here: logind ignores the lid
        # while an external display is attached (HandleLidSwitchDocked),
        # and niri turns eDP-1 off on lid close, leaving the ultrawide
        # as the only output.
        programs.niri.settings.outputs = {
          "LG Electronics LG ULTRAWIDE 602RMJF9M948" = {
            position = {
              x = 0;
              y = 0;
            };
            focus-at-startup = true;
          };
          "eDP-1".position = {
            x = 760;
            y = 1440;
          };
        };

        # Docked, the ultrawide is the main screen: pin the channels to
        # it. niri moves a named workspace to its open-on-output when
        # that output connects and back to a remaining output when it
        # disconnects, so undocked everything lands on the laptop panel
        # as before. "laptop" is reserved for the panel when it's used
        # as a second screen (lid open).
        programs.niri.settings.workspaces =
          lib.listToAttrs (
            map (c: {
              name = "${c.key}-${c.name}";
              value = {
                inherit (c) name;
                open-on-output = ultrawide;
              };
            }) channels
          )
          // {
            "6-laptop" = {
              name = "laptop";
              open-on-output = "eDP-1";
            };
            # Zen mode (desktop/zen-mode.nix) names this one; here it only
            # gets its output. garden-undock keeps it first across docking.
            "0-zen".open-on-output = ultrawide;
          };

        # garden-undock (let block above) as a user service: restarted if
        # it dies, and updated on a switch rather than at the next login.
        systemd.user.services.garden-undock = {
          Unit = {
            Description = "Refocus the right channel after undocking (niri)";
            PartOf = [ "graphical-session.target" ];
            After = [ "graphical-session.target" ];
            X-Restart-Triggers = [ "${garden-undock}" ];
          };
          Service = {
            ExecStart = lib.getExe garden-undock;
            Restart = "on-failure";
            RestartSec = 2;
          };
          Install.WantedBy = [ "graphical-session.target" ];
        };

        # A column alone on a workspace sits centred on the wallpaper: on
        # the 3440 px ultrawide a left-anchored lone window means looking
        # off to the left all day. Two or more columns use the shared
        # "on-overflow" scrolling, so two 50% columns fill the screen
        # edge to edge and switching focus between them doesn't move
        # anything. Centring every focused column ("always") left the
        # pair offset from the screen edges and slid them back and forth
        # on each focus change.
        programs.niri.settings.layout.always-center-single-column = true;

        programs.niri.settings.binds = {
          "Mod+6".action.focus-workspace = "laptop";
          "Mod+Shift+6".action.move-window-to-workspace = "laptop";
          "XF86MonBrightnessUp".action = lib.mkForce {
            spawn = [
              "brightnessctl"
              "set"
              "5%+"
            ];
          };
          "XF86MonBrightnessDown".action = lib.mkForce {
            spawn = [
              "brightnessctl"
              "set"
              "5%-"
            ];
          };
          # Lock: Ctrl+Alt+F1 (VT-switch to GDM greeter) is the only
          # working lock on the ORNL laptop — garden lock and swaylock
          # both fail with the YubiKey/PKCS#11 PAM stack. Unbind
          # Mod+Alt+L so it can't accidentally fire a broken locker.
          # See "Known rough edges" in book/src/machines/work-laptop.md.
          "Mod+Alt+L".action = lib.mkForce { spawn = [ "true" ]; };
          # B for browser: go to the browser channel (starting Zen if it
          # isn't running) instead of opening a new Zen window each time.
          "Mod+B".action = lib.mkForce {
            spawn = [
              (lib.getExe garden-channel)
              "browser"
            ];
          };
        }
        # Channel keys from the table. A channel that starts apps goes
        # through garden-channel; the rest are plain niri actions.
        // lib.listToAttrs (
          lib.concatMap (c: [
            {
              name = "Mod+${c.key}";
              value.action = lib.mkForce (
                if startsApps c then
                  {
                    spawn = [
                      (lib.getExe garden-channel)
                      c.name
                    ];
                  }
                else
                  { focus-workspace = c.name; }
              );
            }
            {
              name = "Mod+Shift+${c.key}";
              value.action = lib.mkForce { move-window-to-workspace = c.name; };
            }
          ]) channels
        );

        # Pins from the channel table. mkAfter puts these after the
        # shared rules (zen.nix sends Zen to research on every machine),
        # and in niri the later rule wins.
        programs.niri.settings.window-rules = lib.mkAfter (
          lib.concatMap (
            c:
            map (a: {
              matches = [ (removeAttrs a [ "run" ]) ];
              open-on-workspace = c.name;
            }) (c.apps or [ ])
          ) channels
        );

        # GitHub over HTTPS on this laptop. ORNL's network lets TCP to
        # external SSH servers open but never delivers the SSH greeting
        # (GitHub, GitLab and Bitbucket alike, port 22 and ssh.github.com
        # :443; ORNL's own SSH hosts answer in <0.1 s), so git over SSH to
        # GitHub hangs or times out "during banner exchange". HTTPS to the
        # same addresses passes. Replace the shared https->ssh rewrite
        # (git/core.nix) with the reverse, so existing clones with
        # git@github.com: / ssh:// remotes go over HTTPS unchanged, and
        # gh (already git's credential helper for github.com) supplies
        # the token. Commit signing is SSH-key based and local, so it is
        # unaffected; code.ornl.gov / code-int stay on SSH below.
        # Pushing .github/workflows/* needs the token's `workflow` scope:
        #   gh auth refresh -s workflow
        programs.git.settings.url = lib.mkForce {
          "https://github.com/".insteadOf = [
            "ssh://git@github.com/"
            "git@github.com:"
          ];
          "https://gist.github.com/".insteadOf = [
            "ssh://git@gist.github.com/"
            "git@gist.github.com:"
          ];
        };

        programs.ssh.settings."code-int code-int.ornl.gov" = {
          User = "git";
          IdentityFile = "~/.ssh/code-int";
          IdentitiesOnly = "yes";
        };

        programs.ssh.settings."code-ornl code.ornl.gov" = {
          User = "git";
          IdentityFile = "~/.ssh/code-ornl";
          IdentitiesOnly = "yes";
        };

        # OLCF HPC systems — RSA SecurID two-factor auth, no multiplexing.
        # After connecting, run `tmux` on home and SSH to internal systems
        # from there — inner hops don't require another token.
        # Sync tmux config: scp ~/.tmux.conf olcf-home:.tmux.conf
        programs.ssh.settings."olcf-home" = olcfSshDefaults // {
          HostName = "home.ccs.ornl.gov";
        };
        # Frontier uses the csc725 project account. Only via the alias:
        # `ssh frontier.olcf.ornl.gov` hits the wildcard block below first
        # (blocks are sorted) and logs in as adanoelle.
        programs.ssh.settings."frontier" = olcfSshDefaults // {
          HostName = "frontier.olcf.ornl.gov";
          User = "adanoelle_csc725_mde";
        };
        programs.ssh.settings."andes" = olcfSshDefaults // {
          HostName = "andes.olcf.ornl.gov";
        };
        programs.ssh.settings."olcf-dtn" = olcfSshDefaults // {
          HostName = "dtn.ccs.ornl.gov";
        };
        programs.ssh.settings."*.ccs.ornl.gov *.olcf.ornl.gov" = olcfSshDefaults;

        # Disable swayidle entirely. Neither garden lock nor swaylock
        # can authenticate with ORNL's YubiKey PAM stack.
        # Lock manually with Ctrl+Alt+F1 (VT-switch to GDM greeter).
        # TODO: automate via `sudo chvt 1` if a sudoers rule becomes
        # possible, or find a non-root VT-switch mechanism.
        services.swayidle.enable = lib.mkForce false;

        # ORNL GlobalProtect VPN (Ubuntu's /usr/bin/globalprotect CLI).
        # The kdi-vpn portal fronts the enclave and OLCF access.
        programs.fish.shellAbbrs = {
          vpn = "globalprotect connect -p kdi-vpn.ornl.gov";
          vpnoff = "globalprotect disconnect";
          vpns = "globalprotect show --status";
        };
      };
  };

  # Forward the ada-work layer into the ORNL work laptop's standalone home.
  den.aspects.ada.provides."LAP155464".includes = [ den.aspects.ada-work ];
}
