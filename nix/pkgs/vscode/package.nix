{
  callPackage,
  vscode-with-extensions,
  vscode-fhs,
  vscode-extensions,
  vscode-utils,
  marketplace,
  plantuml,
  google-chrome,
}:
vscode-with-extensions.override {
  vscode = vscode-fhs;
  vscodeExtensions =
    (with vscode-extensions; [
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
      (yzane.markdown-pdf.override { ungoogled-chromium = google-chrome; })
    ])
    ++ (with marketplace; [
      antfu.file-nesting
      emeraldwalk.runonsave
      huntertran.auto-markdown-toc
      leetcode.vscode-leetcode
      ms-vscode.remote-server
      ms-vscode.vscode-typescript-next
      nisanthchunduru.copy-filepath-with-line-number
      task.vscode-task
      tooltitudeteam.tooltitude
    ])
    ++ [ (callPackage ./herdr-worktree.nix { }) ]
    # The release index has newer versions of these two language servers.
    ++ vscode-utils.extensionsFromVscodeMarketplace [
      {
        publisher = "astral-sh";
        name = "ty";
        version = "2026.136.0";
        arch = "linux-x64";
        sha256 = "a7c6744ade0fcd048ff15133e9e2c49ff2cf15a560537e6ace091e77c2adaf33";
      }
      {
        publisher = "typescriptteam";
        name = "native-preview";
        version = "1.1.0";
        arch = "linux-x64";
        sha256 = "cf5e4afb061729c56eb4ae85ec2233050c186efa70c175c32305574b8bff0a52";
      }
    ];
}
