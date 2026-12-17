# The dev shell's own inputs. The root flake's `dev` partition reads them
# through flake-parts, so they live in this lock and never in the root one,
# which every flake that takes flibrarian as an input copies. Nothing here is
# built from this flake: update an input with
# `nix flake update --flake ./nix/dev <input>`.
{
  inputs = {
    # QA tools direct from their own flakes, never through qahq: qahq would
    # pull every tool into the lock.
    ejectest = {
      url = "github:mlavrinenko/ejectest";
      # Used only by ejectest's own dev shell; cut the qahq dependency.
      inputs.qahq.follows = "";
    };
    linecop.url = "github:mlavrinenko/linecop";
  };

  outputs = _: { };
}
