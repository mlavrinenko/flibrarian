{
  description = "flibrarian";

  nixConfig = {
    extra-substituters = [ "https://mlavrinenko.cachix.org" ];
    extra-trusted-public-keys = [
      "mlavrinenko.cachix.org-1:vNcY3Nf5Y1J0D30uNAwrw44CBHbHDd1tGiA18ANz4XY="
    ];
  };

  inputs = {
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    let
      # i686 is absent on purpose: DuckDB publishes prebuilt extensions only for
      # linux_amd64 and linux_arm64, and we no longer compile them from source.
      supportedSystems = [
        "aarch64-linux"
        "x86_64-linux"
      ];
      nixpkgsFor = inputs.nixpkgs.lib.genAttrs supportedSystems (
        system: import inputs.nixpkgs { inherit system; }
      );
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ flake-parts.flakeModules.partitions ];

      systems = supportedSystems;

      # `nix develop` loads the dev partition, and with it nix/dev's inputs;
      # `nix build` and `nix run` never do.
      partitionedAttrs.devShells = "dev";
      partitions.dev = {
        extraInputsFlake = ./nix/dev;
        module = ./nix/dev/shell.nix;
      };

      perSystem =
        { system, ... }:
        let
          pkgs = nixpkgsFor.${system};
          inherit (pkgs) duckdb;
          duckdbExtensions = import ./nix/duckdb.nix { inherit pkgs system; };

          # Shared by every Rust package here: link the cached stock duckdb, and
          # point both `cargo test` and the installed binaries at the extension
          # tree. --set-default leaves an operator override possible.
          duckdbEnv = {
            nativeBuildInputs = [ pkgs.pkg-config pkgs.makeWrapper ];
            buildInputs = [ duckdb.lib duckdb.dev ];
            DUCKDB_LIB_DIR = "${duckdb.lib}/lib";
            DUCKDB_INCLUDE_DIR = "${duckdb.dev}/include";
            FLIBRARIAN_DUCKDB_EXTENSION_DIR = "${duckdbExtensions}";
            postInstall = ''
              for bin in "$out"/bin/*; do
                wrapProgram "$bin" \
                  --set-default FLIBRARIAN_DUCKDB_EXTENSION_DIR ${duckdbExtensions}
              done
            '';
          };

          frontendNodeModules = pkgs.stdenvNoCC.mkDerivation {
            name = "flibrarian-frontend-node-modules";
            src = ./frontend;
            nativeBuildInputs = [ pkgs.bun ];
            impureEnvVars = pkgs.lib.fetchers.proxyImpureEnvVars;
            dontFixup = true;
            buildPhase = ''
              export HOME=$TMPDIR
              bun install --frozen-lockfile
            '';
            installPhase = ''
              cp -r node_modules $out
            '';
            outputHashMode = "recursive";
            outputHashAlgo = "sha256";
            outputHash = "sha256-3XTe7EjYUWh2aSGYmwLgmuGspj49/WFHQhU40dRKDWA=";
          };

          frontend = pkgs.stdenvNoCC.mkDerivation {
            pname = "flibrarian-frontend";
            version = "0.1.1";
            src = ./frontend;
            nativeBuildInputs = [ pkgs.bun pkgs.nodejs_22 ];
            configurePhase = ''
              export HOME=$TMPDIR
              cp -r ${frontendNodeModules} node_modules
              chmod -R u+w node_modules
              patchShebangs node_modules
            '';
            buildPhase = ''
              bun run build
            '';
            installPhase = ''
              cp -r dist $out
            '';
          };
        in
        {
          packages.default = pkgs.rustPlatform.buildRustPackage (
            duckdbEnv
            // {
              pname = "flibrarian";
              version = "0.1.1";
              src = ./.;
              cargoHash = "sha256-ZvCAMh8smcTNHEEMZxp0TIsNgP2WLdIIJCaieDBmF1U=";
              # CLI only. A workspace-wide build drags in flibrarian-gui, whose
              # gio-sys/webkitgtk stack is not packaged here; the GUI ships through
              # GitHub Releases instead.
              cargoBuildFlags = [ "-p" "flibrarian-cli" ];
              cargoTestFlags = [ "-p" "flibrarian-core" "-p" "flibrarian-cli" ];
            }
          );

          packages.web = pkgs.rustPlatform.buildRustPackage (
            duckdbEnv
            // {
              pname = "flibrarian-web";
              version = "0.1.1";
              src = ./.;
              cargoHash = "sha256-ZvCAMh8smcTNHEEMZxp0TIsNgP2WLdIIJCaieDBmF1U=";
              cargoBuildFlags = [ "-p" "flibrarian-web" ];
              cargoTestFlags = [ "-p" "flibrarian-web" ];
              preBuild = ''
                rm -rf frontend/dist
                cp -r ${frontend} frontend/dist
              '';
            }
          );
        };
    };
}
