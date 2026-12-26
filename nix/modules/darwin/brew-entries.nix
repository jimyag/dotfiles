# Read only literal declarations. Never evaluate Brewfile Ruby in Nix.
{ lib }:
kind: file:
lib.concatMap (
  line:
  let
    match = builtins.match ''${kind} "([A-Za-z0-9@+._-]+)"'' line;
  in
  if lib.hasPrefix "${kind} " line then
    if match == null then throw "Invalid ${kind} declaration in ${toString file}" else match
  else
    [ ]
) (lib.splitString "\n" (builtins.readFile file))
