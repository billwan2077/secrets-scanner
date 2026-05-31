# scan-secrets 🔍

轻量级 Git 敏感信息扫描工具 — 防止把不该上传的代码推到 GitHub。

## 能检测什么

| 级别 | 检测项 |
|------|--------|
| 🔴 HIGH | SSH 私钥、AWS Key、GitHub Token、JWT、密码赋值、数据库连接串 |
| 🟡 MED  | IP 地址（公网/内网）、邮箱、内网域名 |
| 🔵 LOW  | 内部人员名、系统名 |
| 📌 自定义 | 客户名称、项目代号、内网域名（在配置文件中添加） |

## 安装

```bash
git clone <本仓库> ~/secrets-scanner
cd ~/secrets-scanner
./install.sh
```

或者直接使用:

```bash
./scan-secrets --help
```

## 用法

```bash
# 扫描 git 暂存区（最常用 — commit 前检查）
./scan-secrets

# 扫描整个仓库
./scan-secrets --all

# 扫描指定文件
./scan-secrets path/to/config.py

# 安装 git pre-commit hook（自动在每次 commit 前扫描）
./scan-secrets --install-hook

# 使用自定义配置
./scan-secrets --config my-rules.yaml

# JSON 格式输出（给 CI 用）
./scan-secrets --json

# 只看高严重性
./scan-secrets --severity high_severity
```

## 配置

编辑 `.secrets-config.yaml`：

- **客户名** → `patterns.keyword_matches.client_keywords`
- **自定义正则** → `patterns.custom_patterns`
- **白名单** → `allowlist.lines_containing`（行末加 `# allowlist-ok` 跳过）

配置文件查找优先级：
1. 命令行 `--config` 指定
2. Git 仓库根目录下的 `.secrets-config.yaml`
3. `~/.secrets-config.yaml`

## Pre-commit Hook

安装后，每次 `git commit` 都会自动扫描暂存区。
发现敏感信息会阻止提交，安全行加 `# allowlist-ok` 标注即可。

```bash
# 强制提交（绕过 hook）
git commit --no-verify
```

## 退出码

- `0` — 全部通过
- `1` — 发现敏感信息
- `2` — 配置/参数错误
