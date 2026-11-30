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

      cmakePrefixPath = lib.concatMapStringsSep ":" (p: "${p}") gameLibs;
      pkgConfigPath = lib.concatMapStringsSep ":" (p: "${p}/lib/pkgconfig") gameLibs;
    in
    {
      home = {
        packages =
          gameLibs
          ++ (with pkgs; [
            tiled
            ldtk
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
