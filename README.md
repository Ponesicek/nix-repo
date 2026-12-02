# nix-repo

Personal Nix packages, the Nix side of [arch-repo](https://github.com/Ponesicek/arch-repo).
GitHub Actions checks upstream every 6 hours, verifies the release, bumps the
version and hash, builds it, and commits.

| Package | Upstream | Verified by |
|---|---|---|
| `helium` | [Helium](https://helium.computer) ([GitHub](https://github.com/imputnet/helium-linux)) | Detached signature on the official tarball, key pinned in [`pkgs/helium/keys/`](pkgs/helium/keys/) (fingerprint `BE67 7C19 89D3 5EAB 2C5F  26C9 3516 01AD 01D6 378E`, from upstream's README) |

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
