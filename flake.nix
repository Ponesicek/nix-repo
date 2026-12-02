{
  description = "ponesicek's personal Nix packages";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      # every pkgs/<name>/package.nix becomes packages.<name>
      byName =
        callPackage:
        nixpkgs.lib.packagesFromDirectoryRecursive {
          inherit callPackage;
          directory = ./pkgs;
        };
    in
    {
      packages.${system} = byName pkgs.callPackage;

      # for `nixpkgs.overlays = [ ponesicek.overlays.default ]`, builds against your own nixpkgs
      overlays.default = final: _prev: byName final.callPackage;

      checks.${system} = self.packages.${system};

      formatter.${system} = pkgs.nixfmt-tree;
    };
}
