# The dev shell. The root flake's `dev` partition loads this module with the
# inputs of nix/dev/flake.nix beside its own, so none of those inputs reach
# the lock of a flake that takes flibrarian as an input.
{ inputs, ... }:
{
  perSystem =
    { pkgs, system, ... }:
    let
      inherit (pkgs) duckdb;
      duckdbExtensions = import ../duckdb.nix { inherit pkgs system; };
    in
    {
      # For `nix develop`:
      devShells.default = pkgs.mkShell {
        nativeBuildInputs = with pkgs; [
          rustc
          cargo
          clippy
          rustfmt
          rust-analyzer
          pkg-config
          cargo-tauri
          wrapGAppsHook4
          bun
          nodejs_22
          mold
          clang
        ];
        buildInputs = [
          pkgs.openssl
          duckdb.lib
          duckdb.dev
          pkgs.libiconv
          pkgs.webkitgtk_4_1
          pkgs.gtk3
          pkgs.cairo
          pkgs.gdk-pixbuf
          pkgs.glib
          pkgs.dbus
          pkgs.librsvg
          pkgs.libsoup_3
          pkgs.just
          pkgs.worktrunk
          pkgs.parallel
          # `chronic`: check-frontend prints only a failing linter's output.
          pkgs.moreutils
          pkgs.valgrind
          inputs.ejectest.packages.${system}.default
          inputs.linecop.packages.${system}.default
        ];
        shellHook = ''
          # Wire the tracked hooks (.githooks/) on every shell entry; quiet.
          just install-hooks > /dev/null 2>&1
          export XDG_DATA_DIRS="$GSETTINGS_SCHEMAS_PATH"
          export CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER="clang"
          export CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_RUSTFLAGS="-C link-arg=-fuse-ld=mold"
          # RUSTC_WRAPPER comes from the host session (global kache); inherited
          # here, and it never reaches the `nix build` sandbox.
          export DUCKDB_LIB_DIR="${duckdb.lib}/lib"
          export DUCKDB_INCLUDE_DIR="${duckdb.dev}/include"
          export FLIBRARIAN_DUCKDB_EXTENSION_DIR="${duckdbExtensions}"
        '';
      };
    };
}
