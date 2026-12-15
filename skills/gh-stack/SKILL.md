---
name: gh-stack
description: 使用 gh-stack GitHub CLI 扩展管理堆叠分支和拉取请求。适用于创建、同步、重组和合并相互依赖的 PR 链及堆叠差异。
compatibility: 需要 git、已认证的 GitHub CLI、网络访问和 github/gh-stack 扩展。
metadata:
  author: github
  version: "0.0.9"
---

# 管理堆叠拉取请求

使用 `gh stack` 管理线性分支链，每个分支对应一个聚焦的 PR，并以下一层分支为基准。

```text
main -> data-models -> api -> frontend
```

基础改动放在栈的下层，依赖它的使用方放在上层。无关工作使用独立的栈。

## 前置检查

```bash
git rev-parse --git-dir
git status --short
gh --version
gh auth status
gh extension list | rg 'github/gh-stack'
```

获得明确授权后安装：

```bash
gh extension install github/gh-stack
```

存在多个远端时先核实目标，优先用命令支持的 `--remote`。更改仓库默认推送目标需要单独授权。

## 非交互规则

- 调用 `init`、`add` 和基于分支的 `checkout` 时始终传入分支名；省略参数可能触发交互提示。
- 核实每条命令实际影响的仓库、分支和 PR，分别核对各项写入授权。单个 PR 的授权不覆盖依赖层或整栈。跟踪中的栈用 `gh stack view --json` 核实，外部目标按输入和 GitHub 元数据确认。
- 修改下层前核实目标分支、未提交工作和依赖。变基会改写依赖层历史，清除跟踪信息前也要确认范围。
- 按安装版本核对复合命令。全局或项目禁止强推时，不执行使用 `--force-with-lease` 的 `push`、`submit` 或 `sync`。无法确定推送方式或范围时暂停相关写入。
- `sync` 会变基、推送整栈并更新远端栈，`--prune` 涉及删除。`submit --auto` 会推送、创建草稿 PR、修改已有 PR 的基准并更新远端栈，`--open` 会改变评审状态。`link` 不依赖本地跟踪，传入分支时会自动推送并创建缺失的 PR。
- 非交互合并和 `merge --yes` 都可能直接合并整栈。指定 PR 也包含其下层，数字可能优先解析为栈号。仅当已核实实际集合与授权一致时执行，不确定时停止合并。

## 常用流程

以下示例只在满足上述授权和项目限制时使用。创建并提交一个栈：

```bash
gh stack init data-models
# 编辑，然后执行 git add 和 git commit
gh stack add api
# 编辑，然后执行 git add 和 git commit
gh stack add frontend
# 编辑，然后执行 git add 和 git commit
gh stack submit --auto
gh stack view --json
```

修改较低层并更新依赖层：

```bash
gh stack checkout api
# 编辑，然后执行 git add 和 git commit
gh stack rebase --upstack
gh stack push
gh stack view --json
```


执行相关操作前，阅读 [完整命令参考](references/complete-reference.md)，确认准确参数、栈链接、结构调整、冲突恢复、合并队列、退出码和各命令的具体行为。

## 恢复边界

- 变基冲突：解决报告的文件并暂存，然后执行 `gh stack rebase --continue`；无法安全解决时用 `gh stack rebase --abort` 中止。
- 多栈歧义：检出一个明确且不共享的分支，不要猜测。
- GitHub API 失败：重试前检查认证和标准错误输出。
- 栈状态被锁定：重试前确认没有正在运行的 `gh stack` 进程。
- 仓库不支持堆叠 PR：报告限制，不要用无关命令模拟。

## 验证

写入后核对受影响分支、基准、PR 和远端栈状态。本地跟踪使用 `gh stack view --json`，外部目标直接回读 GitHub。报告实际验证范围。
