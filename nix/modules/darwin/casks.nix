# Only read literal cask declarations. Do not evaluate Ruby during Nix evaluation.
{ lib }:
file:
lib.concatMap (
  line:
  let
    match = builtins.match ''cask "([a-z0-9@+._-]+)"'' line;
  in
  if lib.hasPrefix "cask " line then
    if match == null then throw "Unsupported cask declaration in ${toString file}" else match
  else
    [ ]
) (lib.splitString "\n" (builtins.readFile file))
