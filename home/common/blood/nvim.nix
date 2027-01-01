# Blood's Neovim files (filetype detection, indentation, Tree-sitter queries):
# the editors/nvim directory of the Blood repository, at the tag in
# sources.json. The compiler itself comes from mise
# (config/mise/conf.d/global.toml); `just bump-blood` moves both together.
#
# A sparse checkout, because the directory is six small files in a repository
# of a few hundred MB, and upstream publishes it no other way: it is not in
# the release archives and there is no separate plugin repository.
# The hash is in sources.json and changes with the version.
{ lib, fetchFromGitHub }:

let
  sources = lib.importJSON ./sources.json;
in
fetchFromGitHub {
  name = "blood-nvim-${sources.version}";
  owner = "anomalyco";
  repo = "blood";
  rev = "v${sources.version}";
  sparseCheckout = [ "/editors/nvim/" ];
  nonConeMode = true;
  inherit (sources.nvim) hash;
}
