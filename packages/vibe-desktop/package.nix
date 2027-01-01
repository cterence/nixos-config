{
  lib,
  stdenvNoCC,
  fetchurl,
  undmg,
  appimageTools,
  makeWrapper,
}:

let
  pname = "vibe-desktop";
  version = "1.14.0";

  darwin = stdenvNoCC.mkDerivation {
    inherit pname version;

    src = fetchurl {
      url = "https://storage.googleapis.com/mistralai-ci-desktop-app/vibe-${version}.dmg";
      hash = "sha256-+MsCXxH/ILiyh0VgNtQO9p3RNUKjApm8ZVOJ/koLQlo=";
    };

    nativeBuildInputs = [ undmg ];

    sourceRoot = ".";

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -a Vibe.app $out/Applications/
      runHook postInstall
    '';

    # Leave the signed bundle untouched by stdenv fixups.
    dontFixup = true;

    meta = {
      description = "Mistral Vibe desktop app";
      homepage = "https://mistral.ai";
      license = lib.licenses.unfree;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      platforms = [
        "aarch64-darwin"
        "x86_64-darwin"
      ];
    };
  };

  appimage = fetchurl {
    url = "https://storage.googleapis.com/mistralai-ci-desktop-app/vibe-${version}-x86_64-linux.AppImage";
    hash = "sha256-0FEQ6MI7692gWpT1/+ajENnclYHzxGvI31FV6TAvKrU=";
  };

  appimageContents = appimageTools.extract {
    inherit pname version;
    src = appimage;

    # Nix handles updates; remove the read-only AppImage updater config.
    postExtract = ''
      rm $out/resources/app-update.yml
    '';
  };
in
if stdenvNoCC.hostPlatform.isDarwin then
  darwin
else
  appimageTools.wrapAppImage {
    inherit pname version;
    src = appimageContents;

    nativeBuildInputs = [ makeWrapper ];

    extraPkgs = pkgs: [ pkgs.libxkbfile ];

    extraInstallCommands = ''
      install -D --mode 0644 ${appimageContents}/ai.mistral.lechat.desktop.desktop -t $out/share/applications
      install -D --mode 0644 ${appimageContents}/usr/share/icons/hicolor/512x512/apps/le-chat-desktop.png -t $out/share/icons/hicolor/512x512/apps
      substituteInPlace $out/share/applications/ai.mistral.lechat.desktop.desktop \
        --replace-fail "Exec=AppRun" "Exec=vibe-desktop"

      wrapProgram $out/bin/vibe-desktop \
        --set APPIMAGE $out/bin/vibe-desktop
    '';

    # nix-update cannot see the AppImage hash through the extracted src;
    # the CI sweep refreshes it via `--custom-dep appimage`.
    passthru.appimage = appimage;

    meta = {
      description = "Mistral Vibe desktop app";
      homepage = "https://mistral.ai";
      license = lib.licenses.unfree;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      mainProgram = "vibe-desktop";
      platforms = [ "x86_64-linux" ];
    };
  }
