# modules/desktop/measures.nix — sizes that depend on the display
#
# One design, two sets of measures. The garden shell picks its own by the
# width of each output; the terminals and niri's gaps have one value per
# host, set here. Forward one of these from the host
# (provides.to-users). Without either, a host gets 11 pt terminals and
# 12 px gaps.
_: {
  # A 13" panel at arm's length: 80 columns fit in half the screen.
  den.aspects.measures-laptop.homeManager = {
    programs.kitty.font.size = 10;
    programs.ghostty.settings.font-size = 10;
  };

  # Desk monitors.
  den.aspects.measures-desk.homeManager = {
    programs.niri.settings.layout.gaps = 16;
  };
}
