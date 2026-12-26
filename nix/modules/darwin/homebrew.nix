{
  homebrew = {
    enable = true;
    onActivation = {
      autoUpdate = false;
      upgrade = false;
      cleanup = "none";
    };
    casks = [
      "ghostty"
      "font-maple-mono-nl-nf-cn"
      "android-platform-tools"
      "codexbar"
      "bitwarden"
      "google-chrome"
      "loop"
      "macfuse"
      "raycast"
      "stats"
      "thaw"
      "snipaste"
      "orbstack"
      "obs"
      "blender"
      "openscad@snapshot"
      "bambu-studio"
      "lark"
      "onlyoffice"
      "tencent-meeting"
      "telegram-desktop"
      "wechatwork"
      "typora"
      "wechat"
      "dotnet-sdk"
      "zulu"
      "visual-studio-code"
    ];
    vscode = [
      "aaron-bond.better-comments"
      "antfu.file-nesting"
      "catppuccin.catppuccin-vsc"
      "catppuccin.catppuccin-vsc-icons"
      "eamodio.gitlens"
      "emeraldwalk.runonsave"
      "emmanuelbeziat.vscode-great-icons"
      "esbenp.prettier-vscode"
      "formulahendry.code-runner"
      "github.vscode-pull-request-github"
      "golang.go"
      "huacnlee.autocorrect"
      "huntertran.auto-markdown-toc"
      "ms-ceintl.vscode-language-pack-zh-hans"
      "ms-vscode-remote.remote-ssh"
      "ms-vscode-remote.remote-ssh-edit"
      "ms-vscode-remote.remote-wsl"
      "ms-vscode.remote-explorer"
      "ms-vscode.remote-server"
      "ms-vscode.vscode-typescript-next"
      "nisanthchunduru.copy-filepath-with-line-number"
      "pkief.material-icon-theme"
      "rust-lang.rust-analyzer"
      "streetsidesoftware.code-spell-checker"
      "task.vscode-task"
      "timonwong.shellcheck"
      "tooltitudeteam.tooltitude"
      "wakatime.vscode-wakatime"
    ];
  };
}
