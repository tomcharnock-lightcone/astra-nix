{
  description = "A standard way to write a research analysis as a Nix flake";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/319e4cebef10cbb636c6ea392137b52ad105336a";

  outputs =
    { nixpkgs, ... }:
    let
      lib = nixpkgs.lib;
      astra = import ./lib.nix { inherit lib; };
    in
    {
      lib = { inherit (astra) mkFlake; };

      # The schema, as a module: for tools, and for analyses that want to check
      # a sub-analysis on its own.
      modules.analysis = astra.schema;

      # The field reference, rendered from the options' descriptions.
      packages = lib.genAttrs [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ] (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          options = (lib.evalModules { modules = [ astra.schema ]; }).options;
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
