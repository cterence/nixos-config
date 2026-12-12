{ inputs, ... }:
{
  # picard 3.0.6 fails to build on aarch64-darwin (hydra 356712769);
  # pinned to the last green 3.0.5 build's revision (hydra 355684598).
  # Drop the pin when picard is green on unstable again.
  flake-file.inputs.nixpkgs-picard-darwin.url = "github:nixos/nixpkgs/5debd223fced1ca9c9e5d20d59f96b7144a25489";

  # Applied only in the darwin class of desktop-apps, so no platform guard.
  flake.overlays.picard-pinned = _final: prev: {
    inherit (import inputs.nixpkgs-picard-darwin { inherit (prev.stdenv.hostPlatform) system; }) picard;
  };
}
