{ inputs, ... }:
{
  # gfxstream 0.1.2 fails to build on aarch64-darwin (hydra 358206069);
  # pinned to the last green build's revision (hydra 356985151).
  # Drop the pin when nixpkgs#607718 lands and unstable is green again.
  flake-file.inputs.nixpkgs-gfxstream-darwin.url = "github:nixos/nixpkgs/bee1171e669dc9ecb2062239e16aff353f08a928";

  # Applied only in the darwin class of docker, so no platform guard.
  flake.overlays.gfxstream-pinned = _final: prev: {
    inherit (import inputs.nixpkgs-gfxstream-darwin { inherit (prev.stdenv.hostPlatform) system; })
      gfxstream
      ;
  };
}
