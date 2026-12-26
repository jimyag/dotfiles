# 日常维护

```bash
task check
task diff PROFILE=server
task switch PROFILE=server
task verify PROFILE=server
task rollback
```

`task check` 使用 Bash、Zsh、Starship、Git 和 Python 3 核对可复用的函数与 Herdr 模块。用户代切换使用 Nix，遇到冲突先检查现有文件。回滚只允许在本仓库生成的相邻用户代之间进行。

## Git worktree 辅助命令

`gwl` 列出当前仓库的 worktree，并查询本人最近 100 个 PR（含已关闭、已合并）。
优先匹配 `upstream`，再匹配 `origin`；没有 `upstream` 时，自动查询 fork 的上游仓库。
PR 的关联 Issue 会显示在 ISSUE 列；没有关联信息时，尝试从 `issue-<数字>` 分支查询。
找不到匹配 PR 或 GitHub 查询失败时，会在标准错误中提示。

实现位于 [nix/home/bash/git-worktree.sh](../nix/home/bash/git-worktree.sh)。修改后可运行 `bash scripts/test-gwl.sh` 验证查询与回退行为。


## 更新

用 `nix flake update` 更新公开仓库的输入锁，再运行 `nix flake check` 和 `task home:build PROFILE=server`。调用仓库按自己的提交和依赖锁更新。
