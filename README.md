# Rattle-practice

这是 `preview-1` 的 Rattle 学习仓库，当前包含一个 **Rust 方言**小程序，以及一套可实际执行的轻量 CI。

> [!IMPORTANT]
> 仓库现在有两个互相独立的作业：`.github/workflows/rattle.yml` 用普通 `rustc` 检查程序行为；`.github/workflows/rattle-prove.yml` 用 Rattle 编译器对 `verified/` 里的**一条合约**做证明检查。
> 已证明的只有 `verified/src/main.rt` 中 `half` 的那一条性质，**不是**整个程序的行为正确性，也**不是** `src/main.rs`。不要据此声称本仓库"已完成形式化验证"。

## 仓库内容

| 路径 | 说明 |
|---|---|
| [`src/main.rs`](src/main.rs) | 使用 `.rs` 后缀的 Rust 方言示例：读入一个 `u8`，输出整数除以 2 的结果 |
| [`.github/workflows/rattle.yml`](.github/workflows/rattle.yml) | 实际可执行的 Rust 方言冒烟测试 |
| [`Dockerfile`](Dockerfile) | 多阶段构建：用 Rattle 编译器把 `src/main.rs` 编成静态二进制 → `scratch` 运行，最终镜像约 300 KB |
| [`.dockerignore`](.dockerignore) | 构建上下文排除 `.git`、CI 配置、文档、`verified/`、缓存与本机环境文件 |
| [`.github/workflows/docker.yml`](.github/workflows/docker.yml) | 构建 amd64 镜像并推送到 GHCR |
| [`verified/src/main.rt`](verified/src/main.rt) | 带 `ensures` 合约的 Rattle crate：只证明 `half` 的返回值不超过输入 |
| [`verified/proofs/Lib.antt`](verified/proofs/Lib.antt) | 启用 `default_tactic = auto`，让证明器关闭 `half` 的 `returns` 目标 |
| [`verified/BUILD.bazel`](verified/BUILD.bazel) | 把 `verified/` 接进 Bazel 的 `rattle_binary` 规则（**尚未构建验证**，见下文） |
| [`.github/workflows/rattle-prove.yml`](.github/workflows/rattle-prove.yml) | 用 `ghcr.io/nwnuyhs/rattle:full` 镜像执行 `rattle-run --proved` 的证明检查作业 |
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

## 无需配置环境：用 Docker 镜像运行

镜像已发布在 GitHub Container Registry。使用者**只需要装 Docker**，不需要 Rust、Cargo、Bazel 或 Rattle 工具链。

| 项目 | 值 |
|---|---|
| 镜像 | `ghcr.io/preview-1/rattle-practice-2` |
| 标签 | `latest`（默认分支最新）、`vX.Y.Z`（tag）、`sha-<commit>`（可复现） |
| 架构 | **只有 `linux/amd64`**。Rattle 编译器只有 x86-64 版本（需要 AVX2），无法产出 arm64 产物 |
| 基础镜像 | `scratch`（空镜像，无 shell、无包管理器） |
| 构建工具 | Rattle 编译器（`ghcr.io/nwnuyhs/rattle:slim`，按 digest 固定） |
| 运行用户 | `65532:65532`（非 root） |
| 端口 | 无。这是一个从标准输入读一行的命令行程序，不监听端口 |
| 环境变量 | 无 |
| 数据卷 | 不需要，程序不写文件 |

两点需要说清楚：

1. 镜像编译的是 [`src/main.rs`](src/main.rs)，**不是** `verified/` 里那个带合约的 crate。`verified/src/main.rt` 的 `main` 不读标准输入，它只打印三条固定的 `half(...)`，作为证明链路的执行验证；把那种行为做成给使用者运行的镜像没有意义。
2. 镜像构建用的是 `:slim` 工具链，等价于 `rattle-run` 的默认 `--unproved`：**只保证内存安全，不做合约证明检查**。合约与证明由 [`rattle-prove.yml`](.github/workflows/rattle-prove.yml) 在 `:full` 镜像里单独检查。所以「镜像构建成功」不等于「合约被证明过」，这两件事不要混为一谈。

### 1. 关于 GHCR 登录（当前不需要）

`ghcr.io/preview-1/rattle-practice-2` 目前是 **public** 包，`docker pull` 和 `docker run` 都能匿名执行，不需要登录。

只有在下面两种情况才需要登录：fork 后用自己的账号重新推送（GitHub 新建的包默认是 **private**），或者把这个包的可见性改回 private。

```bash
# 用户名填 GitHub 用户名，密码填一个带 read:packages 权限的 PAT
echo "$GHCR_TOKEN" | docker login ghcr.io -u preview-1 --password-stdin
```

只想拉取镜像的话，个人访问令牌只需要 `read:packages` 权限，不必给仓库写权限。

### 2. 拉取并运行

```bash
docker pull ghcr.io/preview-1/rattle-practice-2:latest

# 必须加 -i：程序从标准输入读取
printf '8\n' | docker run --rm -i ghcr.io/preview-1/rattle-practice-2:latest
```

输出：

```
half(8) = 4
```

其它输入：

```bash
printf '7\n'   | docker run --rm -i ghcr.io/preview-1/rattle-practice-2:latest   # half(7) = 3
printf '255\n' | docker run --rm -i ghcr.io/preview-1/rattle-practice-2:latest   # half(255) = 127
```

非法输入会让程序 panic，退出码为 `132`（这个镜像是 Rattle 编出来的，panic 以 `SIGILL` 结束，即 `128 + 4`；同一份源码用 `rustc` 编出来的 `Rattle-practice` 镜像是 `101`）：

```bash
printf 'not-a-number\n' | docker run --rm -i ghcr.io/preview-1/rattle-practice-2:latest
echo "exit=$?"   # exit=132

# 不加 -i 时容器的 stdin 是 /dev/null，读到空串，同样 panic（exit=132）
docker run --rm ghcr.io/preview-1/rattle-practice-2:latest
```

在 Apple Silicon 或其它 arm64 机器上，Docker 会用模拟运行这个 amd64 镜像，命令完全相同，只是多一层转译：

```bash
docker run --rm --platform linux/amd64 -i ghcr.io/preview-1/rattle-practice-2:latest
```

镜像没有该程序的参数、环境变量和挂载目录，所以 `docker run` 不需要 `-e`、`-v`、`-p`。需要从文件喂输入时用 shell 重定向即可：

```bash
echo 42 > input.txt
docker run --rm -i ghcr.io/preview-1/rattle-practice-2:latest < input.txt   # half(42) = 21
```

### 3. 查看日志与停止容器

这是一次性批处理程序，读完一行就退出，正常用法是 `--rm` + 管道，容器会自己结束。要保留容器排查时：

```bash
docker run -d -i --name rattle-b ghcr.io/preview-1/rattle-practice-2:latest

echo 8 | docker attach rattle-b     # 送入输入，程序打印后退出

docker logs rattle-b                # 查看标准输出
docker logs -f rattle-b             # 持续跟随
docker stop rattle-b                # 停止
docker rm rattle-b                  # 删除容器
```

注意：`scratch` 镜像里没有 shell，`docker exec -it rattle-b sh` 之类命令会失败——镜像只包含那一个静态二进制。

### 4. 与 Rattle-practice 一起运行（可选）

本仓库与 [`preview-1/Rattle-practice`](https://github.com/preview-1/Rattle-practice) 的镜像**互不依赖**，不需要容器网络，也不需要互相访问：两者都是独立的命令行程序，各自读 `stdin` 写 `stdout`。因此没有 `depends_on`，也没有共享网络或数据卷。

如果只是想把两个镜像放在一个 compose 文件里统一管理，可以这样写（保存为 `compose.yaml`）：

```yaml
services:
  rattle-a:
    image: ghcr.io/preview-1/rattle-practice:latest
    stdin_open: true
    profiles: ["tools"]

  rattle-b:
    image: ghcr.io/preview-1/rattle-practice-2:latest
    platform: linux/amd64      # Rattle 产物只有 x86-64
    stdin_open: true
    profiles: ["tools"]
```

```bash
# -T 关闭 TTY 分配，否则管道输入会被 compose 拒绝
printf '8\n'   | docker compose run --rm -T rattle-a
printf '255\n' | docker compose run --rm -T rattle-b

docker compose logs -f        # 查看日志
docker compose down           # 停止并清理
```

`profiles` 让这两个服务不会在 `docker compose up` 时被自动拉起——它们是需要输入的一次性命令，用 `docker compose run` 调用才符合语义。

### 5. 自己构建

```bash
docker build -t rattle-practice-2:local .
printf '8\n' | docker run --rm -i rattle-practice-2:local
```

构建只有一个阶段需要联网拉工具链镜像（约 90 MB）；镜像本身是 `scratch`，所以最终体积就是那个二进制的体积（约 300 KB）。`verified/` 被 `.dockerignore` 排除，不参与镜像构建。

## CI 实际做什么

[工作流](.github/workflows/rattle.yml) 在 `push`、`pull_request` 和手动触发时运行一个 `ubuntu-24.04` 作业：

1. 用普通 `git` 检出当前提交，不依赖第三方 Action；
2. 用 `rustc --edition=2021 -O src/main.rs` 编译；
3. 运行程序，检查输入 `8`、`7`、`255` 的输出；并确认非法输入会触发 `unwrap()` 的 panic。

这套检查验证的是示例作为普通 Rust 程序的可编译性与可观察行为。它不运行 Bazel，不构建 Rattle，也不检查任何形式化证明。

另有 [`.github/workflows/docker.yml`](.github/workflows/docker.yml)：在 push 到 `main`、打 `v*` 标签和手动触发时，用 `docker/build-push-action` 构建 `linux/amd64` 镜像并推送到 GHCR；`pull_request` 只构建不推送（fork 没有 `packages: write` 权限）。登录用的是 GitHub 自动注入的 `GITHUB_TOKEN`，仓库里没有任何 PAT 或密钥。镜像推送成功后，同一作业会用 `sha-<commit>` 标签把镜像拉回来，重跑三条输入断言和一条 panic 断言，确保发布的镜像与源码行为一致。这个作业**不做证明检查**，它的全部意义是产出可运行的镜像。

## 合约证明（`verified/`）

`verified/src/main.rt` 是一个独立的 Rattle crate，与 `src/main.rs` 互不影响：

```rattle
#[total]
fn half(even: u8) -> u8
    requires { even % 2 ≡ 0 }
    ensures { result ≡ even / 2 }
{
    even / 2
}
```

**证明的内容**：凡是满足前置条件的调用，返回值都精确等于输入的一半；奇数调用在编译期就被拒绝，不必等到运行期才发现 `half(7) = 3` 这种截断。

**这条合约的诚实局限**：`ensures` 与函数体是同一个表达式，因此它对"实现是否写对"的约束很弱——如果有人把函数体改成 `even / 3`，后置条件会立刻失败，但这条合约本身并没有独立给出一个更强的规格（例如没有规定舍入模式、没有定义非偶数输入的行为）。真正有信息量的是 `requires`：它把定义域从"全部 u8"收窄到"偶数"，并把这个义务交给调用者。

**未被证明的内容**：`src/main.rs`（普通 Rust，无合约）、`main` 函数的行为、标准输入解析路径、以及整个仓库除这条合约之外的一切。

两个语法约束值得记下来，它们是改代码时最容易踩的坑：

1. `#[total]` 表示"不 panic 且会终止"，而且 **total 代码不做 IO**，所以它只能加在纯函数上；
2. 带 `println!` 的 `main` 会做 IO，必须是 `#[unconfined]`，因此 **`main` 不能是 `#[total]`，也不能带 `ensures`**。合约只能挂在被调用的纯函数上。

### 实测记录

`rattle-prove` 作业在提交 `62f6d00` 上通过（约 1 分钟，其中证明检查 6 秒），`Check contracts and proofs` 步骤只有两行输出：

```
▶ Run rattle-run --proved --build-only -o /tmp/half-verified verified
/github/home/.cache/rattleup/verified-7b62135dda54101e/verified.bin
```

上面那次通过的是旧合约（`result ≤ even`）。合约强化成 `requires { even % 2 ≡ 0 }` + `ensures { result ≡ even / 2 }` 之后，`main` 里原来调用 `half(7)`、`half(255)` 的两行必须删掉——它们不满足前置条件，会在编译期被拒绝。强化后的合约在提交 `5fdddd5` 上同样通过（46 秒，其中证明检查 4 秒），说明 `%` 与 `≡` 被 AnTT 接受，且三个偶数调用的前置条件都能被自动证明。

这条路上踩过的两个坑，按出现顺序：

1. **只写合约不写证明**：`rattle-run` 会报 `half has goals that proofs/ doesn't answer`，并打印目标
   `⟦result ≤ even⟧ where even = args.even, result = args.even / 2`——合约被正确解析，但没有答复。
2. **`proofs/Lib.antt` 顶层写 `///` 注释**：AnTT 把它当成声明头，报
   `this is neither a signature ... nor a definition`。该文件只保留声明本身即可。

解法就是启用 `default_tactic = auto`，由 `auto` 自行关闭这个含常数除法的目标，无需手写 AnTT 证明。

### 测试

`verified/src/main.rt` 里有三个 `#[test]`：`half_of_eight_is_four`、`half_of_zero_is_zero`、`half_of_max_even_is_127`。Rattle 在**构建 crate 时**连同 `#[test]` 函数一起做证明检查，所以这些 `assert_eq!` 本身也要被证明器接受——提交 `e99d789` 上这一步已通过。

真正**执行**这些断言需要 `bazel test`，但本仓库使用的 `ghcr.io/nwnuyhs/rattle` 镜像基于 `debian:bookworm-slim` + 预编译 `/opt/rattle`，**不含 Bazel**，除非额外安装 Bazelisk 并承担完整工具链构建，否则跑不了。因此 CI 采用第二种办法：去掉 `--build-only`，直接运行已验证的二进制，并对输出逐行断言：

```yaml
run: |
  out="$(rattle-run --proved -o /tmp/half-run verified)"
  printf '%s\n' "$out" | tr -d '\r' > /tmp/half-run.out
  grep -q '^half(8) = 4$' /tmp/half-run.out
  grep -q '^half(0) = 0$' /tmp/half-run.out
  grep -q '^half(254) = 127$' /tmp/half-run.out
```

实测 stdout：

```
half(8) = 4
half(0) = 0
half(254) = 127
```

在装有 Bazel 与完整 Rattle 工具链的环境里，等价的测试命令是 `bazel test //verified:...`。**该命令没有在本仓库 CI 中运行过**，请不要据此认为 `bazel test` 已通过。

### 与 Bazel 的接线

`verified/BUILD.bazel` 声明了 `verified/` 这个包的 `rattle_binary` 目标（`//verified:half-verified`，依赖 `@rattle//library/std`），模块解析沿用仓库根 `MODULE.bazel` 里对 Rattle 源码归档的 pin。

这条规则**尚未在本仓库中构建验证**，原因和 `bazel test` 相同：CI 用的镜像不含 Bazel，而补齐 Bazel 意味着把 Rattle 从源码自举（4–6 小时 / 12 核 / 32 GiB）。所以当前状态是「接线完成、构建未验证」，与仓库里既有的根 `BUILD.bazel` 目标处于同一状态。

## 真正的 Rattle 验证需要什么

截至 2026-12-24，Anthropic 的 [`anthropics/rattle`](https://github.com/anthropics/rattle) 是研究预览版，**没有 GitHub Release 或可直接下载的官方编译器**。官方路径是在 x86-64 Linux 上从源码自举：官方说明约需 **12 核、32 GiB 内存、4–6 小时**，明显超出普通 GitHub 托管 runner 的适用范围。

替代路径（本仓库 `rattle-prove.yml` 采用的）是社区的非官方镜像 [`ghcr.io/nwnuyhs/rattle`](https://github.com/nwnuyhs/rattle-docker)（2026-12-19 发布）：

| 标签 | 大小 | 行为 |
|---|---|---|
| `latest` / `slim` | 约 90 MB | `rattle-run` 默认 `--unproved`，**跳过证明**，只有内存安全 |
| `full` | 约 4 GB | `rattle-run --proved` 会检查合约与证明 |

关于可信度，需要如实记录：该镜像**非 Anthropic 官方、未背书**；工具链来自 `rattleup` 基于官方 commit `3237c1496` 的预编译版；镜像在公开 Actions 中构建，构建时校验压缩包 SHA-256 与 `bin/rattle` 的 SHA-256（`f33002fb…47e0`），该哈希与多位开发者独立自举的结果一致（[anthropics/rattle#13](https://github.com/anthropics/rattle/issues/13)）。Rattle 本身是研究预览版且未做安全审计，这种证明不应被当作部署级的保证。

此外：

- 不存在的 `mikamika06/rattleup@v1`、`rattle-bazel-setup` 等步骤已从工作流移除；
- 实际存在的 [`rattlelang/rattleup`](https://github.com/rattlelang/rattleup) 是社区预览工具，仅在 Apple Silicon macOS 上安装 AnTT 证明检查器，不安装 Rattle 编译器，也不是 GitHub Action；
- 本仓库保留的 Bazel 文件面向配置好的重型本地或自托管环境，当前 CI 不声称它们构建成功。

想学习 Rattle 的语法与证明，请先阅读上游的 [Rattle 指南](https://github.com/anthropics/rattle/blob/main/rattle/docs/GUIDE.md) 和 [AnTT 入门](https://github.com/anthropics/rattle/blob/main/antt/docs/primer.md)。
