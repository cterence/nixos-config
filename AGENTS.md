# AGENTS.md

Guidance for AI agents working in this repo.

## What this is

Personal nix flake managing NixOS and nix-darwin hosts. Uses
**flake-parts** + **`denful/import-tree`** + **`denful/flake-aspects`**.

- `flake.nix` is **auto-generated — do NOT edit it.** Regenerate with
  `nix run .#write-flake`. Inputs and outputs are declared in-module via
  `flake-file.inputs` / `flake-file.outputs`, then aggregated by
  `flake-file`.
- `import-tree ./modules` auto-discovers every `.nix` file under `modules/`.
  Files are read from the **git tree**, not the working directory — new
  modules MUST be `git add`ed, otherwise they are invisible to the flake.
- Each module registers aspects via `flake.aspects.<name>.<class>` (where
  class is `homeManager`, `darwin`, `nixos`, or `generic`).
- Aspects are activated by listing them in a host's `includes` list:
  `modules/hosts/<host>/configuration.nix` →
  `flake.aspects.<host>.includes = with aspects; [ ... ];`

## Key directories

- `modules/hosts/` — per-host config; `ls modules/hosts` is the host list
- `modules/programs/` — program aspects
- `modules/system/` — system settings and type profiles (base/, types/, settings/)
- `modules/users/` — per-user aspects
- `modules/services/` — service aspects
- `modules/containers/` — container configs (gatus docker-compose stack)
- `modules/overlays/` — nixpkgs overlays
- `modules/nix/` — flake-parts bootstrap, home-manager, lib helpers, sops,
  disko, nixos-anywhere, pkgs-by-name
- `modules/devshells/` — devShells + pre-commit hooks
- `packages/` — custom packages (pkgs-by-name-for-flake-parts)
- `dotfiles/` — raw non-nix config via `path:./dotfiles` flake input
- `secrets/` — sops-encrypted secret files (flake=false input)
- `patches/` — local patches applied in devshells (flake=false input)

An aspect that no host reaches through its `includes` chain is dead code.
Delete the module and its flake input in the same change that disables it.

## Architecture: flake-aspects

Aspects compose per-host config without host-specific conditionals:

- `flake.aspects.<name>.generic` — shared across darwin and nixos
- `flake.aspects.<name>.darwin` — nix-darwin module
- `flake.aspects.<name>.nixos` — NixOS module
- `flake.aspects.<name>.homeManager` — home-manager module

A host (e.g. macbook) lists which aspects to include:
```nix
flake.aspects.macbook = { aspects, ... }: {
  includes = with aspects; [
    system-macos
    terence-desktop
    ssh
  ];
};
```

The `includes` chain applies the `generic`, `darwin`, and `nixos` class
modules to the host automatically. **`homeManager` class modules are NOT
applied automatically.** They land in `self.modules.homeManager.<aspect>`.
A host must import them per user:

```nix
home-manager.users.<user>.imports = [ self.modules.homeManager.<aspect> ];
```

System types in `modules/system/types/` are themselves aspects that compose
other aspects. The hierarchy:

```
system-minimal → system-default → system-cli → {system-desktop, system-server, system-oracle}
                                              system-macos (standalone)
system-personal (composable extra)
```

## Hosts

`ls modules/hosts` is the host list. Each host's authoritative aspect list
is the `includes` block in its `configuration.nix`. Hardware quirks and
operational caveats live as comments in the host's own files (e.g. the
stronghold 120 Hz monitor note in `modules/hosts/stronghold/hardware.nix`).
Read them before touching a host.

## Adding a new module

1. Create the `.nix` file under `modules/`.
2. `git add` the file immediately (import-tree needs it in the tree).
3. Add the aspect name to the relevant host's `includes` list.
4. If the aspect has a `homeManager` class, also import
   `self.modules.homeManager.<aspect>` for the host's user (see
   Architecture).

## Git workflow

For any modifications, ask the user whether to edit on the main branch
without committing or use git worktrees. If using worktrees:

- use the `vibe:worktree` skill; worktrees live under `$VIBE_HOME/worktrees/` (default `~/.vibe/worktrees/`).
- create a PR using gh CLI when finished.

## Applying changes

Agents should NOT run the rebuild/switch themselves. After making changes,
tell the user to apply them so they can review and control the deployment:

- macOS (this machine): `nhs` (alias for `nh darwin switch ~/nix-darwin`)
- NixOS remote hosts: `ssh <host>` then `nixos-rebuild switch --flake .#<host>`
  or the host's `nh` equivalent.
- Oracle hosts (fresh install): `nix develop .#install` (patched
  nixos-anywhere), then `nixos-anywhere --flake .#<host> ... opc@<ip>`.
- Pull + rebuild: `nhup` (alias: `git pull --rebase --autostash && nhs`).

## Conventions

- Format with **nixfmt** (pre-commit: nixfmt + statix + deadnix + gitleaks +
  trufflehog + flake-checker). Run `nix develop` to install hooks.
- Use `${pkgs.<package>}/bin/<binary>` for script/program references — never
  bare command names that rely on PATH resolution.
- Don't hardcode usernames; use `self.lib.username` (= `"terence"`).
- Don't hardcode `User` in ssh config blocks — some hosts don't have a
  `terence` account (e.g. `ssh root@homelab3`).
- `stateVersion`: darwin hosts `= 7`; NixOS hosts `= "25.11"`; HM `= "25.11"`.

## Verification

- Fastest gate: `nix flake check --all-systems` — evals every host under
  `modules/hosts/` plus every system's packages/checks (~1-3 min cold).
- Single host: `nix eval --raw .#darwinConfigurations.<host>.system.drvPath`
  (or the NixOS equivalent).
- NixOS hosts can't be cross-built from macOS. Build coverage is CI's job
  (`.github/workflows/build.yml`: `eval` job gates the per-host build jobs).
- `flake.nix` must match what `nix run .#write-flake` would generate; the
  `check-flake-file` check fails on drift.
- `darwinConfigurations` only gets a shallow check in `nix flake check` —
  eval `.system.drvPath` explicitly for macbook coverage.
- The `packages` output is platform-filtered in
  `modules/nix/tools/pkgs-by-name/pkgs-by-name.nix`. Its `mkForce` must keep
  merging `flake-file.apps` back in: flake-file exposes its writers
  (`write-flake`, `write-inputs`, `write-lock`) under `perSystem.packages`,
  and replacing `packages` wholesale removes them.

## Secrets (sops-nix)

- age-only encryption (no GPG/PGP). One age key per host in `.sops.yaml`.
- Secret files in `secrets/` (flake=false input, `path:./secrets`).
- age key locations: NixOS `/home/terence/.config/sops/age/keys.txt`,
  darwin `/Users/terence/.config/sops/age/keys.txt`.
- sops-nix wired into nixos/darwin/homeManager via `aspects.secrets`
  (`modules/nix/tools/secrets/sops.nix`).
- sops templates preferred over `cat ${secret.path}` at shell startup.
- Edit secrets with `sops secrets/<file>.yaml`.
- When a host is removed, drop its key from `.sops.yaml` and re-encrypt
  with `sops updatekeys secrets/<file>`.

## nixpkgs pins

When a package breaks on unstable, pin a known-good nixpkgs commit as a new
input next to the module that uses it. Pin inputs are declared and explained
in the overlay that needs them; find the current ones with
`grep -rn 'nixpkgs-' modules/`.

Version pins (any historical version of a package, no new input per pin) use
the `multiverse` flake, driven by the **pins sidecar**:

- `modules/pins.nix` is the single source of truth: `flake.pins` with
  `darwin` / `nixos` classes, each pin `{ version, revision?, tracker, reason }`.
  Machine-managed by `pinned-sweep apply` — regenerate, don't hand-edit.
  Version pins resolve to the newest nixpkgs revision shipping that version;
  when a pinned version still fails (deps relocked without a version bump),
  `pinned-sweep pin` freezes it with `revision` — a multiverse date selector
  pinned to the last good Hydra build — until the package goes green on
  unstable again.
- The overlay is wired once in `modules/system/types/base/system-minimal.nix`
  (darwin/nixos classes); modules just use `pkgs.<pkg>` and never mention
  pins. Home-manager follows via `useGlobalPkgs`.
- `pinned-sweep` (see Custom packages) sweeps pins against Hydra's
  `nixpkgs/unstable` builds daily (jobs in `.github/workflows/update-flake.yml`):
  green pins are dropped, red closure packages are pinned at their last good
  version, both via an automerge PR. `build.yml`'s eval job gates the build
  matrix on Hydra-failed closure packages.

Find the last good revision: `nix shell nixpkgs#hydra-check -c hydra-check --channel unstable <pkg>`.

## Custom packages

Auto-discovered by `pkgs-by-name-for-flake-parts` from `packages/` —
`ls packages` is the list. Each `meta.platforms` in `packages/<name>/package.nix`
is authoritative:

| Package            | Platforms | Description                                                                  |
|--------------------|-----------|------------------------------------------------------------------------------|
| `art`              | darwin    | ART raw image editor, repacked from the upstream DMG                          |
| `pinned-sweep`     | all       | Go CLI sweeping multiverse pins against Hydra (`check` / `apply` / `pin`)     |
| `todoist-electron` | darwin    | Todoist, patched + re-signed DMG                                              |
| `vibe-desktop`     | darwin    | Mistral Vibe desktop app from the official GCS DMG (undmg)                    |

Exposed as `.#<name>` and via `pkgs.local.<name>` overlay.

### Updating custom packages

`.github/workflows/update-packages.yml` runs daily (00:30 UTC) and opens an
automerge PR with `nix-update --flake --build`:

| Package            | Version source                                             |
|--------------------|-----------------------------------------------------------|
| `vibe-desktop`     | GCS bucket JSON list API (highest semver `vibe-X.Y.Z.dmg`) |
| `todoist-electron` | `latest-mac.yml` electron-updater appcast                 |
| `art`              | GitHub releases (nix-update auto-detect)                  |

Skipped by CI (no version feed; bump manually with `--version <X.Y.Z>`):
`pinned-sweep`.

Use the upstream nix-update, not `nixpkgs#nix-update`: 1.16.0 (pinned
nixpkgs) fails with "No such file or directory" because it passes an
unrealized store path to `getFlake`; 1.17.0+ works. If the hash prefetch
still fails, prefetch manually and edit the hash in
`packages/<name>/package.nix`:

```bash
nix store prefetch-file --json \
  https://storage.googleapis.com/mistralai-ci-desktop-app/vibe-<X.Y.Z>.dmg
```

## Adding a skill collection

To wire a skills repo (e.g. `github:samber/cc-skills-golang`) into
vibe, edit `modules/programs/skills.nix`:

1. Declare the input in `flake-file.inputs` with `flake = false`.
2. Add an entry to `flake.lib.skills`: `source` = `${inputs.<name>}/<subdir>`,
   `agents` = `[ "vibe" ]`, `flatten = true` to expand the collection one
   sub-skill per entry.
3. Regenerate: `nix run .#write-flake`, then `nix flake lock`
   (adds only the new input).
4. Verify eval: `nix eval --raw .#darwinConfigurations.macbook.system.drvPath`
   (exercises the `readDir` behind `flatten`), then
   `nix flake check --all-systems`.

## Dotfiles

Raw non-nix files in `dotfiles/` (flake=false, `path:./dotfiles`), sourced
declaratively via `inputs.dotfiles`. Every file in it is referenced by a
module — `grep -rn 'inputs.dotfiles' modules` finds the consumer of any
file.

## Maintaining this file

- The tree wins over this file. When they disagree, trust the tree, then
  fix this file.
- Keep only facts that outlive refactors: mechanisms, conventions,
  workflows. For volatile facts (host lists, aspect lists, inputs,
  packages, counts), write the command that prints them.
- Host and package specifics belong next to the code they describe — as
  comments in the host file or overlay — not here.
