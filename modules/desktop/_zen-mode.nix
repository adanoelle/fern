# modules/desktop/_zen-mode.nix — the zen mode scripts
#
# Imported by zen-mode.nix, and by the work laptop's docking service,
# which refits the zen pane when the workspace changes output.
#
# `gaps` is niri's layout.gaps: a column of p% is (output - gap) * p - gap
# wide, so the gap is needed to turn a width back into the same p.
{
  pkgs,
  niri,
  gaps,
}:
rec {
  # Size and centre zen panes for whatever output zen is on: width
  # from the window's recorded pane %, height 75%. Floating windows
  # are sized in pixels and niri does not rescale them when a
  # workspace changes output, so garden-undock calls this on every
  # dock/undock (no argument: every floating window on zen).
  niri-zen-fit = pkgs.writeShellApplication {
    name = "niri-zen-fit";
    runtimeInputs = [
      niri
      pkgs.jq
      pkgs.gnused
    ];
    text = ''
      state="''${XDG_RUNTIME_DIR:-/tmp}/niri-zen"
      zen_id=$(niri msg -j workspaces | jq -r '.[] | select(.name == "zen") | .id')
      [ -n "$zen_id" ] || exit 0
      if [ $# -gt 0 ]; then
        wins="$*"
      else
        wins=$(niri msg -j windows | jq -r --argjson z "$zen_id" \
          '.[] | select(.workspace_id == $z and .is_floating) | .id')
      fi
      for w in $wins; do
        pane=$(sed -n 's/^pane=//p' "$state/$w" 2>/dev/null || true)
        niri msg action set-window-width --id "$w" "''${pane:-50}%" || true
        niri msg action set-window-height --id "$w" 75% || true
        niri msg action center-window --id "$w" || true
      done
    '';
  };

  # Zen mode toggle (Mod+Z). Moves the focused window to the "zen"
  # workspace, where it is the only column and sits centred on the
  # wallpaper; pressing it again sends the window back to the
  # workspace it came from. One window at a time: zen-ing another
  # window sends the current occupant home first. Origins live in
  # $XDG_RUNTIME_DIR/niri-zen/<window id> (workspace ids are stable
  # for a workspace's lifetime). If the origin workspace is gone
  # (niri drops an unnamed workspace once its last window leaves),
  # the window goes to the first channel.
  niri-zen = pkgs.writeShellApplication {
    name = "niri-zen";
    runtimeInputs = [
      niri
      pkgs.jq
      pkgs.coreutils
      pkgs.gnused
      pkgs.gnugrep
      niri-zen-fit
    ];
    text = ''
      state="''${XDG_RUNTIME_DIR:-/tmp}/niri-zen"
      mkdir -p "$state"

      workspaces=$(niri msg -j workspaces)
      zen_id=$(jq -r '.[] | select(.name == "zen") | .id' <<<"$workspaces")
      [ -n "$zen_id" ] || { echo "niri-zen: no workspace named zen" >&2; exit 1; }

      # State per window: origin=<workspace id>, col=<column width %
      # to restore>, pane=<zen pane width %>. Percentages, never
      # pixels: niri rescales percentage widths when a workspace
      # changes output (docking) but keeps pixel widths, which then
      # overflow the 1920 px panel. Files from before this used two
      # bare lines (origin, px); their px width is ignored.
      field() {
        local f="$state/$1"
        [ -f "$f" ] || return 0
        if grep -q '^origin=' "$f"; then
          sed -n "s/^$2=//p" "$f"
        elif [ "$2" = origin ]; then
          sed -n 1p "$f"
        fi
      }

      # Send a window back to where it came from.
      #   send_home <window id> <focus: true|false>
      send_home() {
        local win="$1" focus="$2" origin ref width
        origin=$(field "$win" origin)
        width=$(field "$win" col)
        ref=$(jq -r --argjson id "''${origin:-0}" \
          '.[] | select(.id == $id) | (.name // (.idx | tostring))' <<<"$workspaces")
        if [ -n "$ref" ] && [ "$origin" != "$zen_id" ]; then
          local out
          out=$(jq -r --argjson id "$origin" '.[] | select(.id == $id) | .output' <<<"$workspaces")
          niri msg action move-window-to-tiling --id "$win" 2>/dev/null || true
          niri msg action move-window-to-monitor --id "$win" "$out" 2>/dev/null || true
          niri msg action move-window-to-workspace --window-id "$win" --focus "$focus" "$ref"
        else
          niri msg action move-window-to-tiling --id "$win" 2>/dev/null || true
          local home
          home=$(jq -r 'map(select(.name != null and .name != "zen")) | sort_by(.idx) | first | .name // "1"' <<<"$workspaces")
          niri msg action move-window-to-workspace --window-id "$win" --focus "$focus" "$home"
        fi
        # Restore the column width it had before zen, as a percentage
        # so it stays proportional across docking. set-column-width
        # only acts on the focused column, so this is skipped for a
        # window evicted by a swap (focus stays on the newcomer).
        if [ "$focus" = true ] && [ -n "$width" ]; then
          niri msg action set-column-width "$width%"
        fi
        rm -f "$state/$win"
      }

      focused=$(niri msg -j focused-window)
      win=$(jq -r '.id // empty' <<<"$focused")
      [ -n "$win" ] || exit 0
      ws=$(jq -r '.workspace_id' <<<"$focused")

      if [ "$ws" = "$zen_id" ]; then
        send_home "$win" true
        exit 0
      fi

      # Evict whatever is already in zen (single pane of glass).
      for other in $(niri msg -j windows | jq -r --argjson z "$zen_id" \
          '.[] | select(.workspace_id == $z) | .id'); do
        send_home "$other" false
      done

      # Origin workspace and the column's width as a % of its output,
      # restored on exit; the zen pane starts at the same width.
      out_w=$(niri msg -j focused-output | jq -r '.logical.width')
      pct=$(jq -r --argjson w "$out_w" --argjson g ${toString gaps} \
        '[[((.layout.tile_size[0] + $g) * 100 / ($w - $g) | round), 100] | min, 10] | max' <<<"$focused")
      printf 'origin=%s\ncol=%s\npane=%s\n' "$ws" "$pct" "$pct" > "$state/$win"
      niri msg action move-window-to-workspace --window-id "$win" --focus true zen
      # Float it so it can be shorter than the screen: a tiled
      # window alone in its column always fills the full height.
      # 75% tall keeps the gaze near eye level; width carries over
      # (Mod+R to change it).
      niri msg action move-window-to-floating --id "$win"
      niri-zen-fit "$win"
    '';
  };

  # Mod+R: cycle the 50/75/100% widths, then re-centre a floating
  # (zen) pane, which otherwise grows to the right and drifts
  # off-centre. Tiled columns are left to niri's own scrolling:
  # centring one would pull side-by-side columns off the edges.
  niri-cycle-width = pkgs.writeShellApplication {
    name = "niri-cycle-width";
    runtimeInputs = [
      niri
      pkgs.jq
      pkgs.coreutils
      pkgs.gnused
      pkgs.gnugrep
    ];
    text = ''
      width() { niri msg -j focused-window | jq -r '.layout.window_size[0] // empty'; }
      before=$(width)
      win=$(niri msg -j focused-window | jq -r 'select(.is_floating) | .id // empty')
      niri msg action switch-preset-column-width
      [ -n "$win" ] || exit 0
      # The client commits its new size asynchronously; centring
      # before it lands centres the old width. Wait up to ~0.5 s.
      for _ in $(seq 1 20); do
        [ "$(width)" != "$before" ] && break
        sleep 0.025
      done
      niri msg action center-window

      # A zen pane: remember its new width as a % of the output, so
      # niri-zen-fit can restore it after docking or undocking.
      state="''${XDG_RUNTIME_DIR:-/tmp}/niri-zen"
      if [ -f "$state/$win" ] && grep -q '^origin=' "$state/$win"; then
        out_w=$(niri msg -j focused-output | jq -r '.logical.width')
        pct=$(niri msg -j focused-window | jq -r --argjson w "$out_w" \
          '.layout.window_size[0] * 100 / $w | round')
        sed -i "s/^pane=.*/pane=$pct/" "$state/$win"
      fi
    '';
  };
}
