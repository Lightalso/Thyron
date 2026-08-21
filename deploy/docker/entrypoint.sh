#!/bin/bash
# =============================================================================
# Script: entrypoint.sh
# Purpose: Docker container entrypoint — dispatches to the correct Thyron
#          binary (control, relay, stun, daemon, or CLI)
# 用途: Docker 容器入口点 — 将启动命令分发到正确的 Thyron 二进制文件
#       （控制端、中继、STUN、守护进程或 CLI）
# =============================================================================
set -e

BINARY="$1"
shift 2>/dev/null || true

# Dispatch to the requested binary / 分发到请求的二进制文件
case "$BINARY" in
    thyron-control)
        exec /usr/local/bin/thyron-control "$@"
        ;;
    thyron-relay)
        exec /usr/local/bin/thyron-relay "$@"
        ;;
    thyron-stun)
        exec /usr/local/bin/thyron-stun "$@"
        ;;
    thyron-daemon)
        exec /usr/local/bin/thyron-daemon "$@"
        ;;
    thyron)
        exec /usr/local/bin/thyron "$@"
        ;;
    *)
        echo "Usage: docker run ... <binary> [args]"
        echo "Binaries: thyron-control | thyron-relay | thyron-stun | thyron-daemon | thyron"
        exit 1
        ;;
esac
