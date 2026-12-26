# syntax=docker/dockerfile:1

# 构建阶段：用 Rattle 编译器把 src/main.rs 编译成静态 x86-64 二进制。
#
# 两点如实说明：
# 1. 这个镜像是社区非官方构建（https://github.com/nwnuyhs/rattle-docker），不是 Anthropic 官方产物，
#    因此按 digest 固定，避免 :slim 浮动标签在无提示的情况下换掉工具链。
# 2. :slim 对应 rattle-run 默认的 --unproved 模式，只保证内存安全，**不做合约证明检查**。
#    本仓库的合约证明（verified/）由 .github/workflows/rattle-prove.yml 单独用 :full 镜像检查。
FROM --platform=linux/amd64 ghcr.io/nwnuyhs/rattle@sha256:b56046068a58657786bf1b00683f114d4293eb3d2b7df4f84b05204934849b1f AS build

WORKDIR /src

# 先只复制源码，源码不变时下面的编译层可命中缓存
COPY src ./src

# Rattle 只支持 x86-64（需要 AVX2），没有 arm64 版本，因此本镜像也只有 linux/amd64。
# -o half 产出静态链接的 ELF（约 200 KB），可以直接放进 scratch。
RUN rattle-run --build-only --release -o half src/main.rs

# 运行阶段：scratch（空镜像），只有这一个静态二进制。
# 这里同样固定 amd64：Rattle 产物是 x86-64，镜像不能被标成 arm64 然后在 arm64 上 exec 失败。
FROM --platform=linux/amd64 scratch

COPY --from=build /src/half /usr/local/bin/half

# 用数字 UID/GID 指定非 root 用户；scratch 里没有 /etc/passwd，因此不能用用户名
USER 65532:65532

ENTRYPOINT ["/usr/local/bin/half"]
