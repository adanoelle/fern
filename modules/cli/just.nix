# modules/cli/just.nix — just command runner
#
# Most projects bring just in their own dev shell. This copy is for the
# ones that have a justfile and no dev shell, such as gesso.
_: {
  den.aspects.just.homeManager =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.just ];
    };
}
