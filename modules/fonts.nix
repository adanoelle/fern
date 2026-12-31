# modules/fonts.nix — garden typography (system + home sides)
#
# nixos side: system-wide fonts for NixOS hosts.
# homeManager side: the same fonts via home.packages + user-level
# fontconfig, for standalone homes on foreign distros (the ORNL work
# laptop). NixOS hosts include only the nixos side, so fern is
# unaffected by the homeManager half.
_:
let
  fontPackages =
    pkgs: with pkgs; [
      # Garden typography
      inter # Inter (UI sans-serif), as in Ada's own tools
      commit-mono # Commit Mono (terminal, data); its family is "CommitMono"
      mplus-outline-fonts.githubRelease # M PLUS 1 (Japanese, after Inter)
      ibm-plex # IBM Plex Mono (presenterm), IBM Plex Sans
      liberation_ttf # Liberation Sans — open, metric-compatible with Arial

      # Nerd Font fallbacks (icons)
      nerd-fonts.fira-code
      nerd-fonts.jetbrains-mono
    ];

  defaultFonts = {
    monospace = [
      "CommitMono"
      "IBM Plex Mono"
      "FiraCode Nerd Font"
      "JetBrainsMono Nerd Font"
      "DejaVu Sans Mono"
    ];
    # "M PLUS 1", not "M PLUS 1p": the github release of
    # mplus-outline-fonts ships the newer M PLUS 1 family; "1p" was the
    # older OSDN family and matched nothing.
    sansSerif = [
      "Inter"
      "M PLUS 1"
      "DejaVu Sans"
    ];
    serif = [
      "M PLUS 1"
      "DejaVu Serif"
    ];
  };
in
{
  den.aspects.fonts = {
    nixos =
      { pkgs, ... }:
      {
        fonts = {
          packages = fontPackages pkgs;
          fontconfig = {
            enable = true;
            inherit defaultFonts;
          };
        };
      };

    homeManager =
      { pkgs, ... }:
      {
        home.packages = fontPackages pkgs;
        fonts.fontconfig = {
          enable = true;
          inherit defaultFonts;
        };
      };
  };
}
