_: {
  den.aspects.gamedev.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      gameLibs = with pkgs; [
        entt
        SDL2
        SDL2.dev
        SDL2_image
        SDL2_mixer
        SDL2_mixer.dev
        SDL2_ttf
        glm
        imgui
        tracy
        nlohmann_json
        fmt
        fmt.dev
        spdlog
        spdlog.dev
        box2d
        lua5_4
        sol2
        catch2_3
        stb
      ];

      # LDtk ships as an AppImage, and nixpkgs runs it with appimage-run,
      # which builds its filesystem with bubblewrap. Ubuntu 24.04 lets only
      # programs with an AppArmor profile create user namespaces, and a
      # bwrap in the Nix store has none, so there `ldtk` dies at once with
      # "bwrap: setting up uid map: Permission denied" and no window. On a
      # foreign distribution the AppImage is unpacked in the store instead
      # and its own binary run directly, against the host's libraries as an
      # AppImage expects. --no-sandbox for the same reason as Obsidian
      # (modules/desktop/obsidian.nix): the setuid sandbox helper cannot be
      # setuid in the store.
      ldtk =
        if config.targets.genericLinux.enable then
          let
            unpacked = pkgs.appimageTools.extract {
              pname = "ldtk";
              inherit (pkgs.ldtk) version;
              src = "${pkgs.ldtk}/share/ldtk.AppImage";
            };
          in
          pkgs.runCommand "ldtk-unpacked-${pkgs.ldtk.version}" { } ''
            mkdir -p $out/bin
            cat > $out/bin/ldtk <<EOF
            #!${pkgs.runtimeShell}
            exec ${unpacked}/ldtk --no-sandbox "\$@"
            EOF
            chmod +x $out/bin/ldtk
            ln -s ${pkgs.ldtk}/share $out/share
          ''
        else
          pkgs.ldtk;

      cmakePrefixPath = lib.concatMapStringsSep ":" (p: "${p}") gameLibs;
      pkgConfigPath = lib.concatMapStringsSep ":" (p: "${p}/lib/pkgconfig") gameLibs;
    in
    {
      home = {
        packages =
          gameLibs
          ++ [ ldtk ]
          ++ (with pkgs; [
            tiled
            aseprite
            heaptrack
            renderdoc
            valgrind
            perf
            flamegraph
          ]);

        # Pigment's command-line tool, as its own checkout builds it
        # (`just cli` there). A link out of the store, not a package: the
        # tool is developed alongside the game that runs it, and a rebuild
        # in the checkout has to be the binary on PATH at once, with no
        # switch in between. The link dangles until the tool is first built.
        file.".local/bin/pigment".source =
          config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/src/pigment/src-tauri/crates/pigment-cli/target/release/pigment";
        sessionPath = [ "${config.home.homeDirectory}/.local/bin" ];

        sessionVariables = {
          CMAKE_PREFIX_PATH = cmakePrefixPath;
          PKG_CONFIG_PATH = pkgConfigPath;
        };
      };
    };
}
