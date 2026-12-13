{
  lib,
  stdenvNoCC,
  fetchurl,
  undmg,
  appimageTools,
}:

let
  pname = "vicu";
  version = "3.0.0";

  darwin = stdenvNoCC.mkDerivation {
    inherit pname version;

    src = fetchurl {
      url = "https://github.com/rendyhd/Vicu/releases/download/v${version}/Vicu-${version}-arm64.dmg";
      hash = "sha256-sWnYMHhLsJrmUhivT/JH/z9TyPxATgmaLQpHB1n4oNg=";
    };

    nativeBuildInputs = [ undmg ];

    sourceRoot = ".";

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -a Vicu.app $out/Applications/
      runHook postInstall
    '';

    # Leave the signed bundle untouched by stdenv fixups.
    dontFixup = true;

    meta = {
      description = "Personal task manager for your desktop, powered by Vikunja";
      homepage = "https://github.com/rendyhd/Vicu";
      license = lib.licenses.mit;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      platforms = [ "aarch64-darwin" ];
    };
  };

  appimage = fetchurl {
    url = "https://github.com/rendyhd/Vicu/releases/download/v${version}/Vicu-${version}-x86_64.AppImage";
    hash = "sha256-F99Q/hHMCfkGnIBn0pzsXtluExwNnxoCYjApPR/ZLm0=";
  };

  appimageContents = appimageTools.extract {
    inherit pname version;
    src = appimage;
  };
in
if stdenvNoCC.hostPlatform.isDarwin then
  darwin
else
  appimageTools.wrapAppImage {
    inherit pname version;
    src = appimageContents;

    extraInstallCommands = ''
      install -D --mode 0644 ${appimageContents}/com.rendyhd.vicu.desktop -t $out/share/applications
      install -D --mode 0644 ${appimageContents}/usr/share/icons/hicolor/512x512/apps/vicu.png -t $out/share/icons/hicolor/512x512/apps
      substituteInPlace $out/share/applications/com.rendyhd.vicu.desktop \
        --replace-fail "Exec=AppRun" "Exec=vicu --"
    '';

    # nix-update cannot see the AppImage hash through the extracted src;
    # the CI sweep refreshes it via `--custom-dep appimage`.
    passthru.appimage = appimage;

    meta = {
      description = "Personal task manager for your desktop, powered by Vikunja";
      homepage = "https://github.com/rendyhd/Vicu";
      license = lib.licenses.mit;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      mainProgram = "vicu";
      platforms = [ "x86_64-linux" ];
    };
  }
