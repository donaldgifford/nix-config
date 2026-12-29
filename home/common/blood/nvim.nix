# Blood's Neovim files (filetype detection, indentation, Tree-sitter queries):
# the editors/nvim directory of the Blood repository, at the tag of the pinned
# release, so they always match the installed compiler.
#
# A sparse checkout, because the directory is six small files in a repository
# of a few hundred MB, and upstream publishes it no other way: it is not in
# the release archives and there is no separate plugin repository.
# The hash is in sources.json and changes with the version: `just bump-blood`.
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
