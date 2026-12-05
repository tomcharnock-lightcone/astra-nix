{
  description = "A research project as a Nix flake: what ASTRA adds to Nix, and nothing else";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/319e4cebef10cbb636c6ea392137b52ad105336a";

  outputs =
    { nixpkgs, ... }:
    let
      lib = nixpkgs.lib;
    in
    {
      # Decisions, universes, insights and findings, and their checks.
      modules.default = ./module.nix;

      # The field reference, rendered from the options' descriptions.
      packages = lib.genAttrs [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ] (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          options =
            (lib.evalModules {
              modules = [ ./module.nix ];
              specialArgs = { inherit pkgs; };
            }).options;
        in
        {
          docs =
            (pkgs.nixosOptionsDoc {
              options = removeAttrs options [ "_module" ];
              transformOptions = o: o // { declarations = [ ]; };
            }).optionsCommonMark;
        }
      );
    };
}
