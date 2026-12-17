# Stock DuckDB plus its signed `fts` extension, keyed by the DuckDB version.
#
# `fts` left the DuckDB tree in 1.3, so nixpkgs' duckdb no longer links it.
# Rebuilding duckdb to link it back cost ~50 min of C++ per nixpkgs bump and
# could never be substituted from any binary cache. Instead we keep the
# cached stock duckdb and drop DuckDB's own signed extension build into an
# `extension_directory` tree, which `LOAD fts;` resolves at runtime.
#
# An extension binary only loads into the exact duckdb release it was built
# for, so the table is keyed by version: consumers that override our nixpkgs
# (e.g. a NixOS config with `inputs.nixpkgs.follows`) resolve a different
# duckdb than our own lock does, and both must be listed. An unknown version
# is a hard eval error naming the fix, never a silent fallback.
{ pkgs, system }:
let
  duckdbPlatforms = {
    x86_64-linux = "linux_amd64";
    aarch64-linux = "linux_arm64";
  };

  ftsHashes = {
    "1.4.4" = {
      linux_amd64 = "sha256-gR/HsDZ/H8+pE21u5swUvghRXd/LAa3zuu50dKs8HI4=";
      linux_arm64 = "sha256-Ql18Haj2sfGaSwE4KTdoSnuNUZPNuf8KCcFkkfUS1Uk=";
    };
    "1.5.4" = {
      linux_amd64 = "sha256-vsLUQR/YJHBNY5P38znH48pAOhx1BkMlvOxmSMi0+Ec=";
      linux_arm64 = "sha256-cqhnM9KNrRpNbM5fY9fSQ9Ymumrb7z3ttl5uAD83nnQ=";
    };
    "1.5.5" = {
      linux_amd64 = "sha256-kNbwSeWbWSVmz80ijeMAHrZ5xk6fFEwTjcLNVdqxLNY=";
      linux_arm64 = "sha256-h6jC3d9B05fGF69B5HnU42XdZqnxFc7H54N0BX6AR48=";
    };
  };

  inherit (pkgs.duckdb) version;
  platform = duckdbPlatforms.${system};
  hashes =
    ftsHashes.${version} or (throw ''
      No pinned duckdb fts extension hash for duckdb ${version}.
      Add it to `ftsHashes` in `nix/duckdb.nix`, e.g.:
        nix-prefetch-url https://extensions.duckdb.org/v${version}/${platform}/fts.duckdb_extension.gz
    '');
  fts = pkgs.fetchurl {
    url = "https://extensions.duckdb.org/v${version}/${platform}/fts.duckdb_extension.gz";
    hash = hashes.${platform};
  };
in
pkgs.runCommand "duckdb-extensions-${version}-${platform}" { } ''
  mkdir -p $out/v${version}/${platform}
  gzip -dc ${fts} > $out/v${version}/${platform}/fts.duckdb_extension
''
