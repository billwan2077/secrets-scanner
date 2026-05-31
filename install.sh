#!/bin/bash
# install-secrets-scanner — 一键安装 scan-secrets

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
INSTALL_DIR="${HOME}/.local/bin"
CONFIG_SRC="${SCRIPT_DIR}/.secrets-config.yaml"
CONFIG_DST="${HOME}/.secrets-config.yaml"

echo "📦 安装 scan-secrets..."

# 1. 复制主脚本
mkdir -p "$INSTALL_DIR"
cp "${SCRIPT_DIR}/scan-secrets" "${INSTALL_DIR}/scan-secrets"
chmod +x "${INSTALL_DIR}/scan-secrets"
echo "  ✅ 脚本 → ${INSTALL_DIR}/scan-secrets"

# 2. 复制全局配置（如不存在）
if [ -f "$CONFIG_DST" ]; then
    echo "  ℹ️  用户配置已存在，跳过: ${CONFIG_DST}"
else
    cp "$CONFIG_SRC" "$CONFIG_DST"
    echo "  ✅ 配置 → ${CONFIG_DST}"
fi

# 3. 检查 PATH
case ":${PATH}:" in
    *:"${INSTALL_DIR}":*) 
        echo "  ✅ PATH 已包含 ${INSTALL_DIR}"
        ;;
    *)
        echo "  ⚠️  请将 ${INSTALL_DIR} 加入 PATH:"
        echo "     echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.bashrc"
        echo "     source ~/.bashrc"
        ;;
esac

# 4. 安装 pre-commit hook
echo ""
echo "🔗 安装 pre-commit hook:"
echo "   进入目标仓库后执行:"
echo "   scan-secrets --install-hook"
echo ""

echo "🎉 安装完成！用法:"
echo "   scan-secrets         # 扫描暂存区"
echo "   scan-secrets --all   # 扫描整个仓库"
echo "   scan-secrets --install-hook  # 安装 git hook"
