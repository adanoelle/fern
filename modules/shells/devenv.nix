# modules/shells/devenv.nix — devenv development environment manager
#
# From nixpkgs, not devenv's own flake: built against this flake's
# nixpkgs, the flake's package (it bundles its own Nix and cachix) broke
# whenever nixpkgs moved ahead of it, and nixpkgs carries the same
# release from the binary cache.
_: {
  den.aspects.devenv.homeManager =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.devenv ];
    };
}
