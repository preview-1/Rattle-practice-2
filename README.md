# Rattle-practice

这是 `preview-1` 的 Rattle 学习仓库，当前包含一个 **Rust 方言**小程序，以及一套可实际执行的轻量 CI。

> [!IMPORTANT]
> 当前 CI 用普通 Rust 编译器 `rustc` 编译并检查程序行为，**不是 Rattle 编译器的证明检查**。通过 CI 只说明示例程序按预期运行，不代表已经完成 Rattle 形式化验证。

## 仓库内容

| 路径 | 说明 |
|---|---|
| [`src/main.rs`](src/main.rs) | 使用 `.rs` 后缀的 Rust 方言示例：读入一个 `u8`，输出整数除以 2 的结果 |
| [`.github/workflows/rattle.yml`](.github/workflows/rattle.yml) | 实际可执行的 Rust 方言冒烟测试 |
| [`BUILD.bazel`](BUILD.bazel) | 为将来在受支持的 Rattle 环境中构建而保留的 `rattle_binary` 目标 |
| [`MODULE.bazel`](MODULE.bazel) | 指向固定版本 Rattle 源码的 Bazel 模块覆盖配置（尚未在本仓库中完成构建验证） |

## 示例行为

```rust
fn half(even: u8) -> u8 {
    even / 2
}
```

`main` 从标准输入读取一行，用 `trim().parse::<u8>()` 解析后打印结果：

| 输入 | 输出 | 说明 |
|---|---|---|
| `8` | `half(8) = 4` | 正常路径 |
| `7` | `half(7) = 3` | 无符号整数除法向下截断，`half(7)` 不会 panic |
| `255` | `half(255) = 127` | `u8` 上限内 |
| `not-a-number`、空输入或超过 255 | panic（`unwrap()`） | Rust 方言允许 panic，只承诺内存安全 |

这份代码没有 `requires` / `ensures` 契约。它没有证明 `half` 的数学正确性，也不会在编译期拒绝奇数。未来若改写成带契约的纯 Rattle，可以尝试为 `half` 增加 `requires { even % 2 ≡ 0 }`，但那不属于当前已经验证的内容。

## CI 实际做什么

[工作流](.github/workflows/rattle.yml) 在 `push`、`pull_request` 和手动触发时运行一个 `ubuntu-24.04` 作业：

1. 用普通 `git` 检出当前提交，不依赖第三方 Action；
2. 用 `rustc --edition=2021 -O src/main.rs` 编译；
3. 运行程序，检查输入 `8`、`7`、`255` 的输出；并确认非法输入会触发 `unwrap()` 的 panic。

这套检查验证的是示例作为普通 Rust 程序的可编译性与可观察行为。它不运行 Bazel，不构建 Rattle，也不检查任何形式化证明。

## 真正的 Rattle 验证需要什么

截至 2026-12-24，Anthropic 的 [`anthropics/rattle`](https://github.com/anthropics/rattle) 是研究预览版，**没有 GitHub Release 或可直接下载的官方编译器**。官方路径是在 x86-64 Linux 上从源码自举：官方说明约需 **12 核、32 GiB 内存、4–6 小时**，明显超出普通 GitHub 托管 runner 的适用范围。

此外：

- 不存在的 `mikamika06/rattleup@v1`、`rattle-bazel-setup` 等步骤已从工作流移除；
- 实际存在的 [`rattlelang/rattleup`](https://github.com/rattlelang/rattleup) 是社区预览工具，仅在 Apple Silicon macOS 上安装 AnTT 证明检查器，不安装 Rattle 编译器，也不是 GitHub Action；
- 本仓库保留的 Bazel 文件面向配置好的重型本地或自托管环境，当前 CI 不声称它们构建成功。

想学习 Rattle 的语法与证明，请先阅读上游的 [Rattle 指南](https://github.com/anthropics/rattle/blob/main/rattle/docs/GUIDE.md) 和 [AnTT 入门](https://github.com/anthropics/rattle/blob/main/antt/docs/primer.md)。
