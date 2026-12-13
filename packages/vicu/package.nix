{
  lib,
  stdenvNoCC,
  fetchurl,
  undmg,
}:

stdenvNoCC.mkDerivation rec {
  pname = "vicu";
  version = "3.0.0";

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
}
