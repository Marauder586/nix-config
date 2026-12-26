# direnv + nix-direnv: auto-load a project's flake devShell on `cd`
# (`echo 'use flake' > .envrc && direnv allow`). Split out of `development`
# so slim hosts like cherry can take it without the whole toolchain.
{
  flake.modules.homeManager.direnv = {
    programs.direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
  };
}
