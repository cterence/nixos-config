---
name: pin-unstable-package
description: Use when a package fails to build on nixpkgs unstable — a red Build or lock-update PR names a package, Hydra shows a failing build for a package in a host closure, or the user reports a package broken after switching. Also covers removing a stale pin when the package is green on unstable again.
---

# Pin a broken unstable package

One job: make a host use a known-good version of a package while nixpkgs
unstable builds it red. Remove the pin when unstable is green again.

## Pin

1. Identify the package and the failing derivation from the build log or
   the user's report. Confirm the failure is upstream, not caused by
   local changes.
2. Find the last green build:

   ```bash
   nix shell nixpkgs#hydra-check -c hydra-check --channel unstable <pkg>
   ```

   Take the newest passing build and its id from the URL. Unfree
   packages and packages with empty `hydraPlatforms` have no Hydra data.
   For those, find the last good nixpkgs revision by git history instead.
3. Resolve that build's nixpkgs revision:

   ```bash
   eid=$(curl -fsSL -H 'Accept: application/json' \
     https://hydra.nixos.org/build/<id> | jq -r '.jobsetevals[0]')
   curl -fsSL -H 'Accept: application/json' \
     "https://hydra.nixos.org/eval/$eid" \
     | jq -r '.jobsetevalinputs.nixpkgs.revision'
   ```
4. Create `modules/overlays/<pkg>.nix` following the pinned-input
   convention. `modules/overlays/picard.nix` is the minimal example:
   - declare `flake-file.inputs.nixpkgs-<pkg>.url = "github:nixos/nixpkgs/<rev>"`,
   - define `flake.overlays.<pkg>-pinned` that imports the input,
   - apply the overlay in the aspect that installs the package. Scope it
     to the broken platform when only one platform is broken.
   Keep the why in a two-line comment: the upstream issue or Hydra build
   id, and when to drop the pin.
5. `git add` the new file, then regenerate:
   `nix run .#write-flake` and `nix flake lock`.
6. Verify: eval the affected host's `.system.drvPath`, then
   `nix flake check --all-systems`.
7. Land the pin on main. The open lock-update PR picks it up on rebase
   and turns green.

## Unpin

Run hydra-check for the package. When unstable is green, delete the
overlay file and its wiring, regenerate, verify. A pin must not outlive
its breakage.

## Rules

- Never edit flake.nix by hand. Regenerate it.
- Agents never run the rebuild or switch. The user applies changes
  (AGENTS.md, "Applying changes").
- Follow the repo git workflow (AGENTS.md, "Git workflow").
