{ pkgs, ... }:

let
  plantuml = pkgs.plantuml.override { jre = pkgs.zulu27; };
  code = pkgs.vscode-with-extensions.override {
    vscode = pkgs.vscode-fhs;
    vscodeExtensions =
      (with pkgs.vscode-extensions; [
        ms-vscode.cpptools
        ms-python.python
        charliermarsh.ruff
        yzhang.markdown-all-in-one
        (jebbs.plantuml.override { inherit plantuml; })
        ms-kubernetes-tools.vscode-kubernetes-tools
        redhat.vscode-yaml
        ms-vscode.cmake-tools
        aaron-bond.better-comments
        catppuccin.catppuccin-vsc
        catppuccin.catppuccin-vsc-icons
        eamodio.gitlens
        emmanuelbeziat.vscode-great-icons
        esbenp.prettier-vscode
        formulahendry.code-runner
        github.vscode-pull-request-github
        golang.go
        huacnlee.autocorrect
        ms-ceintl.vscode-language-pack-zh-hans
        ms-vscode-remote.remote-ssh
        ms-vscode-remote.remote-ssh-edit
        ms-vscode.remote-explorer
        pkief.material-icon-theme
        rust-lang.rust-analyzer
        streetsidesoftware.code-spell-checker
        timonwong.shellcheck
        wakatime.vscode-wakatime
        (yzane.markdown-pdf.override { ungoogled-chromium = pkgs.google-chrome; })
      ])
      ++ pkgs.vscode-utils.extensionsFromVscodeMarketplace [
        {
          publisher = "astral-sh";
          name = "ty";
          version = "2026.48.0";
          arch = "linux-x64";
          sha256 = "db30a54346f567420ddefbb3846a2008be58cc60f5c22ced2a72076e51ef412a";
        }
        {
          publisher = "antfu";
          name = "file-nesting";
          version = "2.0.1";
          sha256 = "3100a6e027da2251829a9bd693619450a8ccbaf14d8ede636f9122b0b2256162";
        }
        {
          publisher = "emeraldwalk";
          name = "runonsave";
          version = "1.0.3";
          sha256 = "c53f5f22049b9c011be0a41df43dd124c86e3d3c84eb99277e1b9c5e0aa7078e";
        }
        {
          publisher = "huntertran";
          name = "auto-markdown-toc";
          version = "3.1.3";
          sha256 = "c214338e1ef44be9c9b36a95596274124d2e78d09b6160f33433460515e528b1";
        }
        {
          publisher = "leetcode";
          name = "vscode-leetcode";
          version = "0.18.4";
          sha256 = "8a218af979937fd44e692224b1def5007109b5ab62a5e6f1997238bf9afd9cff";
        }
        {
          publisher = "ms-vscode";
          name = "remote-server";
          version = "1.5.4";
          sha256 = "c74cc3d8ca2531a8bc70274d7e7f247f9f1c7fba0d7ba5c7d420d47e927f65ac";
        }
        {
          publisher = "ms-vscode";
          name = "vscode-typescript-next";
          version = "6.0.20260416";
          sha256 = "fe5bcfddad882783e1c1386fc7427cc0371c876b5ed84cecf2fd0b87d0396e98";
        }
        {
          publisher = "nisanthchunduru";
          name = "copy-filepath-with-line-number";
          version = "0.0.5";
          sha256 = "29c8a9734dbeffdffc7e8ea2ce3f1cbc371d99398da3a4130b1e857a0b4c5f26";
        }
        {
          publisher = "task";
          name = "vscode-task";
          version = "1.0.1";
          sha256 = "bbde80192bc209ae6c9f1de20e5679dd5170c81c2e414219cf0b9634c70ad1c6";
        }
        {
          publisher = "tooltitudeteam";
          name = "tooltitude";
          version = "1.57.6";
          arch = "linux-x64";
          sha256 = "8f658de1c2d95f166f381bc9cb9835a028fa8723245988a6ee3933f61e137f01";
        }
        {
          publisher = "typescriptteam";
          name = "native-preview";
          version = "0.20260706.1";
          arch = "linux-x64";
          sha256 = "eb25acd7219b180483f3ec4f70fe462ecddf008ae81cf5b200dc95e8052d12e3";
        }
      ];
  };
in
{
  environment.systemPackages = [
    code
    plantuml
    pkgs.wakatime-cli
    pkgs.ruff
    pkgs.ty
  ];
}
