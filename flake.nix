{
  description = "greycard – raw editor, from the upstream release AppImage";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    # Upstream publishes an x86_64 Linux AppImage for 0.13.1 (no aarch64 one).
    flake-utils.lib.eachSystem [ "x86_64-linux" ] (system:
      let
        pkgs = import nixpkgs { inherit system; };
        lib = pkgs.lib;

        pname = "greycard";
        version = "0.13.1";

        src = pkgs.fetchurl {
          url = "https://github.com/jessolmstead/greycard/releases/download/v${version}/greycard-${version}-linux-x86_64.AppImage";
          # From the release's SHA256SUMS (checked against the download).
          hash = "sha256:c121b0da9cc92a87cc66fcc9ea94f2c73d8e6d61ac310d9a91b7c5e6402aed76";
        };

        # Only used to pull the desktop entry and icon out of the image.
        extracted = pkgs.appimageTools.extract { inherit pname version src; };

        wrapped = pkgs.appimageTools.wrapType2 {
          inherit pname version src;

          # Upstream bundles its binaries, ONNX Runtime and Dawn. It expects the host
          # to supply glibc, fontconfig and the graphics stack (Vulkan, Wayland, X11).
          # GPU drivers come from /run/opengl-driver, which the FHS env links in.
          extraPkgs = pkgs: with pkgs; [
            vulkan-loader
            libGL
            fontconfig
            freetype
            wayland
            libxkbcommon
            xorg.libX11
            xorg.libXcursor
            xorg.libXi
            xorg.libXrandr
            stdenv.cc.cc.lib   # libstdc++ / libgcc_s
          ];

          extraInstallCommands = ''
            install -Dm444 ${extracted}/greycard.desktop $out/share/applications/greycard.desktop
            install -Dm444 ${extracted}/greycard.svg \
              $out/share/icons/hicolor/scalable/apps/greycard.svg
            substituteInPlace $out/share/applications/greycard.desktop \
              --replace-fail "Exec=greycard-ui" "Exec=$out/bin/greycard"
          '';

          meta = {
            description = "Raw photo editor with accurate color";
            homepage = "https://github.com/jessolmstead/greycard";
            license = lib.licenses.gpl3Plus;
            mainProgram = "greycard";
            platforms = [ "x86_64-linux" ];
            sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
          };
        };

        # The AppRun entry point runs the editor, or the command line with --cli first.
        greycard-cli = pkgs.writeShellScriptBin "greycard-cli" ''
          exec ${wrapped}/bin/${pname} --cli "$@"
        '';
      in {
        packages = {
          default = wrapped;
          greycard = wrapped;
          cli = greycard-cli;
        };

        apps = {
          default = { type = "app"; program = "${wrapped}/bin/${pname}"; };
          cli = { type = "app"; program = "${greycard-cli}/bin/greycard-cli"; };
        };
      });
}
