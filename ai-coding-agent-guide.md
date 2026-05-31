# AI Coding Agent 完全指南

> **Codex CLI** (OpenAI) 和 **Claude Code** (Anthropic，内部代号 Antigravity)
> 两大 AI 自主编码 CLI 的工具 + 技巧 + Skill + Hook 全攻略

---

# 第一篇：Codex CLI

## 一、简介

Codex CLI 是 OpenAI 推出的自主编码 CLI 工具。和 Cursor/Copilot 不同，它是**全自主运行**的——你给一个需求，它自己读代码、写代码、跑命令、修 bug。

- 安装：`npm install -g @openai/codex`
- 运行：`codex exec "用 Rust 写一个 CLI 计算器"`
- 需要在 git 仓库内运行

## 二、编码技巧与最佳实践

### 🎯 任务提词技巧

```
# ❌ 不好的提法
codex exec "修复登录bug"

# ✅ 好的提法
codex exec "修复登录模块的token刷新问题。具体症状：access_token过期后refresh_token调用返回401。涉及文件：src/auth/token.ts。需要添加retry逻辑并用新的access_token重放原始请求"
```

**关键原则：**
1. **指明涉及文件** — 缩小搜索范围，减少 token 浪费
2. **描述症状而非方案** — 告诉它症状（"返回401"），让它自己决定方案
3. **约定方言** — "用中文注释"、"用pytest"、"ESM模块"

### 🚀 三大运行模式

| 模式 | 命令 | 适用场景 |
|------|------|----------|
| **安全模式** | `codex exec "..."` | 沙箱内运行，自动批准对工作区的更改 |
| **YOLO模式** | `codex exec --yolo "..."` | 无沙箱无批准，最快但最危险 |
| **会话模式** | `codex`（不带参数） | 需要多轮对话的复杂任务 |

> **建议:** 日常用 exec 安全模式，只有确信安全时才用 --yolo

### 🧠 任务分解技巧

不要试图一次完成巨量工作。分阶段提任务：

```
# 第1轮：规划
codex exec "分析 src/ 下的文件结构，写出重构plan.txt"

# 第2轮：执行
codex exec "按 plan.txt 的第1-3步执行重构"

# 第3轮：测试
codex exec "为重构后的代码添加单元测试，确保覆盖所有公开 API"
```

### 🔧 常用 Flags

| Flag | 作用 |
|------|------|
| `exec "prompt"` | 单次执行，完成即退出 |
| `--yolo` | 跳过所有确认（危险） |
| `--slow` | 使用 o3 级别的深度推理 |
| `--model <name>` | 指定模型 |

### 🔄 并行执行

用 git worktree 实现真正的并行：

```bash
# 创建独立 worktree
git worktree add -b fix/auth /tmp/fix-auth main
git worktree add -b feat/api /tmp/feat-api main

# 在两个 worktree 中并行工作
codex exec --yolo "修复auth模块超时问题，提交" --workdir /tmp/fix-auth &
codex exec --yolo "添加新的API端点 /v2/users，提交" --workdir /tmp/feat-api &

# 等待完成后推送
wait
```

## 三、Skill 怎么写

Codex 没有官方的 skill 系统，但可以用它的 `CLAUDE.md` 等效机制和系统提示钩子。

### 方法 1：项目级规则文件

Codex 会在当前目录读取 `.claude/` 或项目根目录的规则文件。创建一个 `.claude/instructions.md`：

```markdown
## 项目约定
- 使用 TypeScript + ESM 模块
- 测试用 Vitest，放在 __tests__/
- 所有 API 错误返回标准格式 { code, message, details }
- 必须写 JSDoc 注释
- Git commit message 遵循 Conventional Commits
```

### 方法 2：放到系统提示中

将常用 skill 写入一个文件，通过 shell 注入：

```bash
codex exec "$(cat skills/react-query.md)" "为UserProfile组件添加React Query数据获取"
```

## 四、Hook 怎么部署

Codex 本身没有 hook 系统，但你可以通过**包装脚本**实现类似的效果：

### Pre-exec Hook（执行前检查）

```bash
#!/bin/bash
# codex-wrapper.sh — 在调用 codex 前自动运行安全检查

# Pre-hook: 检查是否有未提交更改
if ! git diff --quiet; then
  echo "⚠️  有未提交的更改，建议先 commit"
  read -p "继续? (y/N) " -n 1
  echo
  [[ $REPLY =~ ^[Yy]$ ]] || exit 1
fi

# 执行原始的 codex
exec codex "$@"
```

别名替换：
```bash
alias codex='/path/to/codex-wrapper.sh'
```

### Post-exec Hook（执行后自动化）

```bash
# 用一个 shell 函数包裹 codex
codex() {
  command codex "$@"
  local exit_code=$?
  
  # Post-hook: 运行 linter
  if [ $exit_code -eq 0 ] && [ -f "package.json" ]; then
    npm run lint 2>/dev/null || true
  fi
  
  # Post-hook: 更新索引
  if [ $exit_code -eq 0 ]; then
    ctags -R . 2>/dev/null || true
  fi
  
  return $exit_code
}
```

## 五、最热门的 Skills（实用模板）

### 1. 代码评审 Skill
```markdown
# Code Review Checklist
当要求评审代码时，检查以下项目：
- 是否存在 SQL 注入/XSS 风险
- 是否有硬编码的密码或 Token
- 错误处理是否完整
- 是否有未使用的 import/变量
- 测试覆盖是否充分
```

### 2. 数据库迁移 Skill
```markdown
# Database Migration
生成迁移文件时：
- 必须包含 up/down 双向迁移
- up 必须使用事务包裹
- 先用 COPY 然后 rename 的方式处理大表
- 不要直接 ALTER COLUMN type，用新列转换
```

### 3. API 开发 Skill
```markdown
# API 开发规范
- 所有接口遵循 RESTful 设计
- 请求/响应用 camelCase，数据库用 snake_case
- 分页统一用 ?page=1&size=20
- 错误响应格式: { error: { code, message, details } }
- 状态码必须规范（201创建/400参数/401未登录/403无权限/404不存在/500服务端）
```

---

# 第二篇：Claude Code (Antigravity)

## 一、简介

Claude Code（内部代号 Antigravity）是 Anthropic 的自主编码 CLI。相比 Codex，它的生态更丰富：原生支持 **CLAUDE.md**、**Skills**、**Hooks**、**MCP**、**Sub-agents**。

- 安装：`npm install -g @anthropic-ai/claude-code`
- 运行：`claude`（交互式）或 `claude -p "task"`（打印模式）
- 模型：默认 Claude Sonnet，可用 Opus/Haiku

## 二、编码技巧与最佳实践

### 🎯 提词技巧

#### 打印模式（推荐用于单次任务）
```
# ❌ 模糊指令
claude -p "优化这个API"

# ✅ 精准指令
claude -p "重构 src/api/users.ts 的 getUser 方法：
- 添加分页参数 (page, size)
- 添加请求超时重试（最多3次，指数退避）
- 添加 TypeScript 类型声明
- 写单元测试覆盖正常/超时/错误三种场景"
```

#### 提示词工程的进阶技巧

| 技巧 | 说明 | 示例 |
|------|------|------|
| **人物设** | 指定角色 | "你是一个SRE专家，关注稳定性" |
| **约束前置** | 先说规则再说任务 | "规则：只读不改。分析这个文件的性能问题" |
| **输出格式** | 规定输出格式 | "输出 markdown 表格，含文件名、行号、风险等级" |
| **逐步提示** | 分步引导 | "先列出问题，再给出修复方案" |
| **反面提示** | 告诉它不要做什么 | "不要修改数据库 schema，不要更改公共 API 签名" |

### 🚀 三大运行模式

| 模式 | 命令 | 适用场景 |
|------|------|----------|
| **打印模式** | `claude -p "task"` | 单次任务，无交互，最适合自动化 |
| **交互模式** | `claude` | 多轮对话，可追问、改方向 |
| **工作树模式** | `claude --worktree feature-x` | 在隔离的 git worktree 中操作 |

### 🔑 最实用的 Flags

| Flag | 作用 | 推荐度 |
|------|------|--------|
| `-p` | 打印模式（非交互，清洁） | ⭐⭐⭐⭐⭐ |
| `--model haiku` | 用 Haiku（便宜，适合简单任务） | ⭐⭐⭐⭐ |
| `--max-turns 5` | 限制 Agent 循环次数 | ⭐⭐⭐⭐⭐ |
| `--allowedTools Read,Edit,Bash` | 限制工具权限 | ⭐⭐⭐⭐⭐ |
| `--output-format json` | JSON 输出，适合 CI | ⭐⭐⭐⭐ |
| `--dangerously-skip-permissions` | 跳过所有权限确认 | ⭐⭐⭐ |
| `--fallback-model haiku` | 主模型降级时自动切 Haiku | ⭐⭐⭐⭐ |
| `--bare` | 最快启动（跳过插件/hook/MCP发现） | ⭐⭐⭐ |

### ✅ 推荐 Flags 组合

```
# 快速修 bug
claude -p "修复这个" --allowedTools "Read,Edit" --max-turns 5

# 安全代码评审
claude -p "代码评审" --allowedTools "Read" --model haiku --max-turns 1

# 复杂重构
claude -p "重构用户模块" --max-turns 15 --model sonnet

# CI 环境
claude --bare -p "运行全部测试并报告失败" --output-format json
```

### 🧠 高效工作流

#### 1. 小步快跑
```
claude -p "在 types.ts 添加 PaginationParams 类型，包含 page/size/total 字段" --max-turns 3
claude -p "为 IUserService 接口添加分页查询方法" --max-turns 5
claude -p "实现 UserService.findWithPagination() 方法" --max-turns 8
claude -p "写单元测试覆盖分页功能" --max-turns 10
```

#### 2. 管道式工作
```bash
# 先分析 → 再修改 → 最后验证
claude -p "分析 src/ 下的代码结构，输出 TODO 列表" --allowedTools Read -p | tee todo.md
claude -p "按 todo.md 的第1-3项执行修改" --max-turns 15
claude -p "运行测试并验证修改是否正确" --allowedTools "Read,Bash" --max-turns 5
```

#### 3. 使用 `!` 前缀直接执行命令
在交互模式中，`!` 前缀直接执行 bash 而不是发送给 AI：
```
!npm test          # 直接运行测试
!git log --oneline # 直接看 git 日志
!cat package.json  # 直接读文件
```

#### 4. 使用 `@` 引用文件
```
@./src/auth.ts @./src/types.ts 帮我看看这两个文件的类型定义是否一致
```

#### 5. 使用 `#` 快速写入记忆
```
# 数据库连接串放在 .env 文件中
# mypy 检查配置在 pyproject.toml 的 [tool.mypy] 段
```

### 📊 上下文管理

| 上下文水位 | 症状 | 处理 |
|-----------|------|------|
| < 70% | 正常运行 | 继续 |
| 70-85% | 精度开始下降 | 用 `/compact` |
| > 85% | 幻觉风险激增 | `/compact` 或新会话 |

在交互模式下用 `/context` 查看当前使用情况。

### 💰 成本控制

```
# 设预算上限
claude -p "..." --max-budget-usd 1.0

# 设循环上限
claude -p "..." --max-turns 5

# 简单任务用便宜模型
claude -p "..." --model haiku --max-turns 3

# 加 fallback 模型防超预算
claude -p "..." --fallback-model haiku
```

> 最小成本约 $0.05（系统提示缓存创建），单次简单任务约 $0.08-0.20

## 三、Skill 怎么写

Claude Code 的 Skill 系统在 `~/.claude/skills/` 和 `.claude/skills/` 目录下。这是一个**全自动调用**的机制——当你提任务时，Claude 会判断当前任务匹配哪个 skill，自动加载。

### Skill 文件结构

```markdown
# .claude/skills/react-component.md

当要求创建 React 组件时：
1. 使用函数组件 + TypeScript
2. 属性用 interface 定义，导出
3. 组件放在 src/components/ 下
4. 同目录创建 index.ts 统一导出
5. 样式用 CSS Modules (ComponentName.module.css)
6. 写单元测试放在 __tests__/ 下
7. 使用 React Testing Library 而非 Enzyme
```

### Skill vs Slash Command 区别

| | Skill | Slash Command |
|--|-------|---------------|
| **触发方式** | 自动（AI根据任务匹配） | 手动（输入 `/xxx`） |
| **位置** | `.claude/skills/` | `.claude/commands/` |
| **典型用途** | 编码规范、架构约定 | 部署流程、重复性操作 |
| **参数** | 无 | 支持 `$ARGUMENTS` |

### Slash Command 示例

```
# .claude/commands/deploy.md
部署流程：
1. 运行完整测试套件
2. 构建 Docker 镜像，tag: $ARGUMENTS（默认 latest）
3. 推送到 registry
4. 更新 k8s deployment
```

使用：`/deploy v1.2.3`

### 推荐的 Skill 分层

```
.claude/skills/
├── language-rules.md        # 语言级约定（TypeScript配置、Python风格）
├── project-architecture.md  # 项目架构（目录结构、数据流）
├── testing-patterns.md      # 测试规范（用什么框架、mock策略）
├── api-design.md            # API设计规范（REST/GraphQL约定）
├── error-handling.md        # 错误处理模式
└── commit-conventions.md    # Commit Message 规范
```

每个 skill 文件应该：
1. **第一行描述触发条件** — "当要求xxx时："
2. **用数字列表** — 清晰可循
3. **具体而非模糊** — "2空格缩进" 好过 "代码风格一致"
4. **不超过15条规则** — 太多 Claude 记不住

### 高级：带示例的 Skill

```markdown
# .claude/skills/api-error-handling.md

当创建 API 错误处理时：

## 规则
1. 所有错误返回统一格式: { code, message, details }
2. HTTP 状态码规则: 400参数错误/401未登录/403无权限/404不存在/409冲突/500服务端
3. 使用自定义 Exception 类而非直接 throw Error

## 正确示例
```typescript
class ApiError extends Error {
  constructor(
    public statusCode: number,
    public code: string,
    message: string,
    public details?: Record<string, unknown>
  ) {
    super(message);
  }
}

// 使用
throw new ApiError(404, 'USER_NOT_FOUND', '用户不存在', { userId });
```

## 错误示例
```typescript
// ❌ 不要直接抛对象
throw { status: 404, message: 'not found' };
```
```

## 四、Hook 怎么部署

Hook 是 Claude Code 最强大的自动化机制之一。它在**事件触发**时运行自定义脚本。

### 配置文件位置

```json
// 项目级: .claude/settings.json（git跟踪，团队共享）
// 个人级: ~/.claude/settings.json（全局生效）
{
  "hooks": { ... }
}
```

### 8种 Hook 类型全解

| Hook 类型 | 触发时机 | 典型用途 |
|-----------|----------|----------|
| `UserPromptSubmit` | 用户提交问题后，AI处理前 | 输入校验、日志记录 |
| `PreToolUse` | 工具执行前 | 安全门禁、阻止危险命令 |
| `PostToolUse` | 工具执行后 | 自动格式化、运行 linter |
| `Notification` | 权限请求或等待输入时 | 桌面通知 |
| `Stop` | AI回答完成后 | 完成日志、状态更新 |
| `SubagentStop` | 子 Agent 完成后 | Agent 编排 |
| `PreCompact` | 上下文压缩前 | 备份对话记录 |
| `SessionStart` | 会话开始后 | 加载开发环境上下文 |

### 最实用的 Hook 场景

#### 场景 1：自动 Lint（PostToolUse）
```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Write(*.py)",
        "hooks": [
          { "type": "command", "command": "ruff check --fix $CLAUDE_FILE_PATHS" }
        ]
      },
      {
        "matcher": "Write(*.ts)",
        "hooks": [
          { "type": "command", "command": "npx prettier --write $CLAUDE_FILE_PATHS && npx eslint --fix $CLAUDE_FILE_PATHS" }
        ]
      }
    ]
  }
}
```

#### 场景 2：安全门禁（PreToolUse）
```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "if echo \"$CLAUDE_TOOL_INPUT\" | grep -qE 'rm -rf |git push --force|drop table'; then echo '🚫 危险命令已阻止！'; exit 2; fi"
          }
        ]
      }
    ]
  }
}
```

#### 场景 3：提交前检查（UserPromptSubmit）
```json
{
  "hooks": {
    "UserPromptSubmit": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "if [ -f \"$CLAUDE_PROJECT_DIR/package-lock.json\" ]; then npm audit --audit-level=high 2>/dev/null || true; fi"
          }
        ]
      }
    ]
  }
}
```

#### 场景 4：完成通知（Stop）
```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "echo \"[$(date '+%H:%M:%S')] Claude完成了一轮工作\" >> /tmp/claude-activity.log"
          }
        ]
      }
    ]
  }
}
```

### Hook 环境变量

| 变量 | 内容 |
|------|------|
| `CLAUDE_PROJECT_DIR` | 当前项目路径 |
| `CLAUDE_FILE_PATHS` | 正在修改的文件（多个空格分隔） |
| `CLAUDE_TOOL_INPUT` | 工具参数（JSON 格式） |
| `CLAUDE_HOOK_TYPE` | 当前 hook 类型名称 |

### Matcher 语法

```
Write(*.py)               # 所有 .py 文件的写入
Bash(npm run *)           # npm run 开头的命令
Bash(git push *)          # git push 命令
Read                       # 所有文件读取
Edit                       # 编辑已有文件
mcp__github__*             # GitHub MCP 工具
```

### Hook 常见陷阱

1. **`exit 2` 阻止** — PreToolUse 中 `exit 2` 告诉 Claude 不要重试
2. **`exit 1` 允许重试** — 工具失败但可以重试
3. **`exit 0` 允许继续** — 正常通过
4. **Hook 不要重** — 不要在 Hook 中再次调用 claude，会死循环
5. **Matcher 要精确** — `Write(*.py)` 比 `Write` 更安全

## 五、最热门的 Skills（社区流行模板）

### 1️⃣ Python 项目规范
```markdown
# Python 开发规范
- Python 3.11+, 用 pyproject.toml 管理依赖
- 类型注解必须（mypy strict 模式）
- 测试用 pytest + pytest-cov（目标 90%+）
- import 顺序：标准库 → 第三方 → 本地
- 异步代码用 asyncio + anyio
- 日志用 loguru 或 structlog
- 数据库用 SQLAlchemy 2.0 async
```

### 2️⃣ TypeScript/React 规范
```markdown
# TypeScript/React 规范
- Strict 模式，noImplicitAny 开启
- React 18+ 函数组件，Hooks 优先
- 状态管理用 Zustand(轻) 或 Jotai(微)
- API 请求用 TanStack Query (React Query)
- 样式用 Tailwind CSS
- 测试用 Vitest + Testing Library
- 组件放在 src/components/，页面在 src/pages/
- 自定义 Hook 放在 src/hooks/
```

### 3️⃣ Git Commit 规范
```markdown
# Git Commit 规范
Commit Message 格式:
<type>(<scope>): <subject>

type: feat|fix|refactor|test|docs|chore|style
scope: 模块名（可选）
subject: 中文或英文，不超过72字符

示例:
feat(auth): 添加 OAuth2.0 登录支持
fix(api): 修复用户列表分页偏移量错误
refactor: 将 request 模块拆分为独立服务
```

### 4️⃣ 代码评审 Skill
```markdown
# 代码评审 Checklist
当要求代码评审时，检查以下逐项：
- [ ] 安全漏洞（注入、XSS、CSRF、路径遍历）
- [ ] 敏感信息泄露（密码、API Key、密钥）
- [ ] 边界条件（空值、极值、并发）
- [ ] 性能问题（N+1查询、内存泄漏、大循环）
- [ ] 类型安全（any滥用、类型断言过多）
- [ ] 错误处理（try-catch缺失、错误被吞掉）
- [ ] 可维护性（Magic Number、过长函数、重复代码）
- [ ] 测试覆盖（缺少单元测试/集成测试）
```

### 5️⃣ API 开发 Skill
```markdown
# REST API 开发规范
- 版本化: /api/v1/**
- 资源命名: 复数名词 /api/v1/users
- 过滤器: /api/v1/users?role=admin&status=active
- 排序: /api/v1/users?sort=-created_at（减号=降序）
- 分页: /api/v1/users?page=1&per_page=20
  - 响应包含 meta: { total, page, per_page, total_pages }
- 关系: /api/v1/users/:id/orders
- 操作: POST /api/v1/users/:id/activate（非CRUD用动词）
- 响应规范: 成功用 data 包裹，错误用 error
```

### 6️⃣ Docker/部署 Skill
```markdown
# Docker 最佳实践
- 多阶段构建：build stage → production stage
- 基础镜像用 Alpine 或 distroless
- package 安装后清理缓存（rm -rf /var/cache/apk/*）
- 非 root 用户运行
- HEALTHCHECK 指令必加
- .dockerignore 排除 node_modules/.git/__pycache__
- 标签用 git commit SHA，不用 latest
```

### 7️⃣ 测试规范 Skill
```markdown
# 测试规范
- 单元测试：覆盖所有纯函数和工具类
- 集成测试：覆盖 API 端点（模拟外部服务）
- E2E 测试：覆盖关键用户路径
- 命名规范：describe('模块名') → it('应该...')
- Mock 原则：只 mock 边界（网络/文件系统），业务逻辑不 mock
- 测试数据：用 factory_boy/Builders 而非 fixture
```

### 8️⃣ MCP 服务器集合
```json
// .claude/settings.json 中的 MCP 配置
{
  "mcpServers": {
    "github": {
      "command": "npx @modelcontextprotocol/server-github"
    },
    "postgres": {
      "command": "npx @anthropic-ai/server-postgres",
      "args": ["--connection-string", "postgresql://localhost/mydb"]
    },
    "puppeteer": {
      "command": "npx @anthropic-ai/server-puppeteer"
    },
    "filesystem": {
      "command": "npx @anthropic-ai/server-filesystem",
      "args": ["/tmp"]
    }
  }
}
```

---

# 第三篇：对比速查

| 维度 | Codex CLI | Claude Code |
|------|-----------|-------------|
| **安装** | `npm i -g @openai/codex` | `npm i -g @anthropic-ai/claude-code` |
| **单次执行** | `codex exec "..."` | `claude -p "..."` |
| **交互模式** | `codex` | `claude` |
| **Skill 系统** | ❌ 无原生支持 | ✅ `.claude/skills/*.md` 自动加载 |
| **Hook 系统** | ❌ 无原生支持 | ✅ 8种事件Hook，Pre/PostToolUse等 |
| **MCP 集成** | ❌ | ✅ 原生支持 |
| **子 Agent** | ❌ | ✅ `.claude/agents/*.md` |
| **CLAUDE.md** | ❌ | ✅ 项目级记忆 |
| **模型** | o3-mini / o3 | Sonnet / Opus / Haiku |
| **YOLO 模式** | ✅ `--yolo` | ✅ `--dangerously-skip-permissions` |
| **JSON 输出** | ❌ | ✅ `--output-format json` |
| **成本上限** | ❌ | ✅ `--max-budget-usd` |
| **并行执行** | ✅ worktree 模式 | ✅ worktree + tmux |
| **CI 友好度** | ⭐⭐⭐ | ⭐⭐⭐⭐⭐ |
| **适合团队** | 个人/小团队 | 团队协作 |
| **GitHub 集成** | 手动 | `--from-pr` 原生支持 |

---

# 附录：我的环境（供您参考）

目前你的机子上：
- **OpenCode CLI** v1.15.3 已安装（路径: `/usr/bin/opencode`）
- **Auth**: DeepSeek 已配置（`opencode run --model deepseek/deepseek-chat`）
- **Codex CLI**: 未安装（需 `npm install -g @openai/codex`）
- **Claude Code**: 未安装（需 `npm install -g @anthropic-ai/claude-code` + Anthropic API Key）
