{ inputs, ... }:
{
  # gitstatus fails on aarch64-darwin: the romkatv_libgit2 1.9.7 it builds
  # does not compile (hydra 358207106); pinned to the last green revision
  # (hydra 357992854). Drop the pin when unstable is green again.
  flake-file.inputs.nixpkgs-gitstatus-darwin.url = "github:nixos/nixpkgs/056ceb33a9ad6fb7918998ac14e77d3c6edd22f9";

  # Applied only in the darwin class of shell, so no platform guard.
  flake.overlays.gitstatus-pinned = _final: prev: {
    inherit (import inputs.nixpkgs-gitstatus-darwin { inherit (prev.stdenv.hostPlatform) system; })
      gitstatus
      ;
  };
}
