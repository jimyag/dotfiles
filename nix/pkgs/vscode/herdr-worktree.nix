{ lib, vscode-utils }:
let
  manifest = lib.importJSON ./herdr-worktree/package.json;
in
# Herdr's VS Code button asks this extension to show a worktree's changes.
vscode-utils.buildVscodeExtension {
  pname = manifest.name;
  inherit (manifest) version;
  src = ./herdr-worktree;
  sourceRoot = "herdr-worktree";
  vscodeExtPublisher = manifest.publisher;
  vscodeExtName = manifest.name;
  vscodeExtUniqueId = "${manifest.publisher}.${manifest.name}";
}
