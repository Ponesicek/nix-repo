# nix-repo

Personal Nix packages, the Nix side of [arch-repo](https://github.com/Ponesicek/arch-repo).
GitHub Actions checks upstream every 6 hours, verifies the release, bumps the
version and hash, builds it, and commits.

| Package | Upstream | Verified by |
|---|---|---|
| `helium` | [Helium](https://helium.computer) ([GitHub](https://github.com/imputnet/helium-linux)) | Detached signature on the official tarball, key pinned in [`pkgs/helium/keys/`](pkgs/helium/keys/) (fingerprint `BE67 7C19 89D3 5EAB 2C5F  26C9 3516 01AD 01D6 378E`, from upstream's README) |
| `crypt` | [Crypt](https://anoma.ly/crypt/) ([GitHub](https://github.com/anomalyco/crypt)), dev channel | Ed25519 signature on the release metadata (`update.json`), the same check as upstream's installer; key pinned in [`pkgs/crypt/keys/`](pkgs/crypt/keys/), also compiled into the app for its own updater. The metadata names the `.deb`'s SHA-256 |
| `openmono` | [OpenMono](https://openmono.com) ([GitHub](https://github.com/anomalyco/openmono)), full family + Nerd Fonts build | GitHub's SHA-256 digest for each release asset (no upstream signature) |
| `opencode-rune` | [OpenCode (Rune)](https://github.com/anomalyco/opencode-rune), the native Rust desktop app, dev channel | Upstream doesn't sign Linux packages, so two sources must agree: the anoma.ly release feed (upstream's download links) and GitHub's SHA-256 digest of the same `.deb` on the mirrored release. Revoked versions are skipped |
| `hex` | [Hex](https://anoma.ly/hex/) ([GitHub](https://github.com/anomalyco/hex)), voice dictation, the prebuilt `.deb` | GitHub's SHA-256 digest of the release asset (no upstream signature on Linux packages) |

## Use it

```nix
# flake.nix
inputs.ponesicek = {
  url = "github:Ponesicek/nix-repo";
  inputs.nixpkgs.follows = "nixpkgs-unstable"; # or "nixpkgs"
};

# any module (pass `inputs` via specialArgs)
environment.systemPackages = [ inputs.ponesicek.packages.x86_64-linux.helium ];
```

`nix flake update ponesicek` + rebuild picks up new versions. Try one without
installing: `nix run github:Ponesicek/nix-repo#helium`.

## Layout

```
pkgs/<name>/package.nix   the recipe (the PKGBUILD)
pkgs/<name>/sources.json  version + hash, written only by update.sh
pkgs/<name>/update.sh     checks upstream, verifies, rewrites sources.json
pkgs/<name>/keys/         pinned upstream signing keys
scripts/update.sh         runs every update.sh, builds what changed (CI does this)
```

Every directory under `pkgs/` with a `package.nix` is picked up automatically.

## Add a package

1. `pkgs/<name>/package.nix`, reading `version` and `hash` from `sources.json`.
2. `pkgs/<name>/update.sh` that verifies upstream (signature, signed checksums,
   or at least a checksum upstream's own updater uses) before writing `sources.json`.
3. `./scripts/update.sh && nix build .#<name>`.
