---
name: obsidian-feishu-wikisync
version: 1.0.0
description: >
  Obsidian vault 与飞书 Wiki 双向同步。支持三种模式：push-only（Obsidian→飞书）、
  pull-only（飞书→Obsidian）、bidirectional（双向）。参照 Obsidian Sync 的
  内容 hash 变更检测和冲突副本策略。保留 vault 文件夹层级为 wiki 树状结构。
  [[wikilinks]] 自动转为纯文本。
  当用户提到"同步飞书"、"obsidian 推到飞书"、"飞书 wiki 同步"、"obsidian feishu"、
  "导出知识库到飞书"、"从飞书拉回 obsidian"等时，必须使用此 skill，
  即使用户没有明说"同步"两字，只要涉及 Obsidian 与飞书 wiki 之间的内容流转也要触发。
argument-hint: <obsidian vault 路径，或省略使用当前目录>
allowed-tools: [Bash, Read, Write, Glob, Grep, Agent, mcp__feishu-mcp-pro__wiki_list_spaces, mcp__feishu-mcp-pro__wiki_list_nodes, mcp__feishu-mcp-pro__wiki_create_node, mcp__feishu-mcp-pro__wiki_get_node, mcp__feishu-mcp-pro__wiki_move_node, mcp__feishu-mcp-pro__wiki_rename_node, mcp__feishu-mcp-pro__doc_write, mcp__feishu-mcp-pro__doc_read, mcp__feishu-mcp-pro__doc_fetch, mcp__feishu-mcp-pro__doc_create, AskUserQuestion]
---

# Obsidian ↔ 飞书 Wiki 双向同步

## 概览

本 skill 将 Obsidian vault 的 markdown 文件与飞书 Wiki 空间保持同步。
核心原理：内容 MD5 hash 比对检测变更，revision_id 追踪飞书版本，冲突时生成副本。

**状态文件**：vault 根目录 `.feishu-sync.json`

**脚本位置**：`~/.claude/skills/obsidian-feishu-wikisync/scripts/`

---

## 工作流路由

根据用户输入关键词自动选择：

| 触发词 | 工作流 |
|--------|--------|
| "初始化"、"配置"、"init"、"绑定飞书" | init |
| "推送"、"push"、"上传到飞书" | push |
| "拉取"、"pull"、"从飞书同步到本地" | pull |
| "同步"、"sync"、"双向"（无方向词时默认） | sync |
| "状态"、"status"、"哪些变了"、"diff" | status |

---

## 工作流 1：init

**目的**：首次配置 vault 与飞书 wiki space 的绑定关系。

### 步骤

1. **确认 vault 路径与同步范围**
   - 使用参数指定的路径，若无参数则用当前目录
   - 验证目录存在且包含 `.md` 文件
   - 检测到 `wiki/entities/`、`wiki/topics/`、`wiki/synthesis/` 等 llm-wiki 标准结构时：
     提示"检测到 llm-wiki 结构，建议只同步 `wiki/` 子目录而非整个 vault"
   - 用户确认后，将同步根目录记录到状态文件 `sync_root` 字段（默认 "." 即整个 vault）

2. **选择飞书 Wiki 空间**
   ```
   调用 wiki_list_spaces → 展示列表让用户选择
   ```

3. **选择同步模式**
   - 用 AskUserQuestion 让用户选择：push-only（推荐，知识库场景本地为 source of truth）/ bidirectional / pull-only
   - 检测到 vault 含 `wiki/entities/` 或 `wiki/topics/` 结构时，额外提示"检测到 llm-wiki 结构，推荐 push-only"
   - 选了 push-only 后，pull/sync 命令仍可用，会提醒"当前模式是 push-only，确定要拉取吗？"

4. **创建飞书根节点**
   - 询问是否使用已有节点还是新建
   - 新建时调用 `wiki_create_node`，title="Obsidian 同步"
   - 同时创建归档子节点 `wiki_create_node`，title="归档（本地删除）"

5. **写入状态文件**
   ```bash
   # 写入 <vault_root>/.feishu-sync.json
   {
     "space_id": "<选择的 space_id>",
     "root_node_token": "<创建的根节点 token>",
     "sync_mode": "<选择的模式>",
     "sync_root": "<同步根目录，默认 '.' 或 'wiki/'>",
     "last_sync": "<当前 ISO 时间>",
     "mappings": {},
     "archive_node_token": "<归档节点 token>"
   }
   ```

6. **运行 status** 展示初始差异（所有本地 .md 文件显示为"新增未推送"）

---

## 工作流 2：push（Obsidian → 飞书）

**目的**：将本地变更推送到飞书 Wiki。

### 步骤

1. **读取状态文件**
   ```bash
   bash ~/.claude/skills/obsidian-feishu-wikisync/scripts/state.sh <vault_root> get
   ```

2. **扫描本地文件**
   ```
   Glob: <vault_root>/**/*.md（排除 .feishu-sync.json、.obsidian/）
   ```

3. **计算 hash 并分类**
   对每个文件调用 `hash-file.sh`，与 mappings 中 `last_hash` 比对：

#### 3a. 新增文件（mappings 无记录）

```
对文件路径的每一层目录：
  - 检查该目录是否已有对应的 wiki node（从 mappings 中查找目录映射）
  - 若无 → wiki_create_node（parent = 上一层目录的 node_token 或 root_node_token）
  - 记录目录 → node_token 映射

wiki_create_node 创建文件节点 → wiki_get_node 拿 obj_token
cat 文件内容 | bash strip-wikilinks.sh → 清理后的 markdown
doc_write(document_id=obj_token, markdown=清理后内容)
更新 mappings[相对路径] = {node_token, obj_token, last_hash, feishu_revision, last_sync}
```

#### 3b. 已变更文件（hash ≠ last_hash）

```
从 mappings 拿 obj_token
cat 文件内容 | bash strip-wikilinks.sh → 清理后的 markdown
doc_write(document_id=obj_token, markdown=清理后内容)
更新 last_hash, feishu_revision, last_sync
```

#### 3c. 重命名检测（优先于删除判断）

```
对 mappings 中文件不存在的条目，检查是否有"新增文件"与其 hash 相同：
  若找到 hash 匹配 → 识别为重命名：
    wiki_rename_node(space_id, node_token, title=新文件名)
    若目录也变了 → wiki_move_node 移到新父节点
    更新 mappings：删除旧路径，添加新路径（保留原 node_token、obj_token）
    从"新增文件"列表中移除该文件（避免重复创建）
```

#### 3d. 本地已删除（mappings 有记录但文件不存在，且未匹配到重命名）

```
wiki_move_node(space_id, node_token, target_parent_token=archive_node_token)
提示："已将 {filename} 移至飞书归档节点"
从 mappings 中移除该条目（或标记 archived: true）
```

4. **更新状态文件**
   ```bash
   更新 last_sync 时间戳，写回 .feishu-sync.json
   ```

5. **输出摘要**
   ```
   ✓ 推送完成：新增 {N} 个，更新 {M} 个，重命名 {R} 个，归档 {K} 个
   ```

---

## 工作流 3：pull（飞书 → Obsidian）

**目的**：将飞书 Wiki 的变更拉回本地。

### 步骤

1. **检查已映射文件的飞书版本**
   ```
   对 mappings 中每个条目：
     doc_fetch(document_id=obj_token, scope="full") → 读 revision_id
     若 revision_id > feishu_revision → 标记为"飞书已变更"
   ```

2. **拉取变更内容**
   ```
   对每个飞书已变更的文件：
     doc_fetch 获取完整 markdown 内容
     写入本地文件路径
     更新 mappings 中的 feishu_revision, last_hash, last_sync
   ```

3. **检测飞书新增节点**
   ```
   wiki_list_nodes(space_id, parent_node_token=root_node_token) → 递归遍历
   找出不在 mappings 中的节点（排除 archive_node_token 子树）
   列出新节点让用户确认是否拉取
   确认后：doc_fetch 获取内容 → 写入对应路径 → 更新 mappings
   ```

4. **飞书侧删除/移动检测**
   ```
   对 mappings 中的节点，若 wiki_get_node 返回其 parent 已变为 archive_node_token：
     提示用户"飞书侧 {filename} 已被归档，本地文件保留，请手动处理"
     不自动删除本地文件
   ```

5. **更新状态文件**

6. **输出摘要**
   ```
   ✓ 拉取完成：更新 {N} 个，新增 {M} 个
   ```

---

## 工作流 4：sync（双向 + 冲突检测）

**目的**：双向同步，自动处理无冲突变更，冲突时生成副本。

**模式判断**：读取 `sync_mode`，若为 `push-only` → 跳过冲突检测，直接执行 push 逻辑（本地覆盖飞书，无需查飞书 revision）。若为 `pull-only` → 直接执行 pull 逻辑。仅 `bidirectional` 才进入下面的完整冲突检测流程。

### 步骤（bidirectional 模式）

1. **收集两侧变更**
   ```
   本地变更集 = {路径: hash ≠ last_hash 的文件}
   飞书变更集 = {路径: revision_id > feishu_revision 的文件}
   ```

2. **分类处理**

#### 2a. 仅本地变更 → push 逻辑

#### 2b. 仅飞书变更 → pull 逻辑

#### 2c. 双侧都变更（冲突）

```
对冲突文件：
  feishu_content = doc_fetch 获取飞书最新内容
  local_content = Read 本地文件

  尝试三路合并：
    base = 上次同步时的内容（可从 last_hash 重建或简化为逐行比对）
    若无冲突行 → 自动合并，写入本地 + doc_write 推飞书

  合并失败：
    生成冲突副本：
      "{原文件名} (Conflicted copy feishu {YYYYMMDD-HHmm}).md"
    冲突副本 = 本地版本
    原文件 = 飞书版本（Last-Write-Wins）
    doc_write 保持飞书版本不变
    提示用户手动合并
```

3. **处理新增和删除**（同 push/pull 逻辑）

4. **更新状态文件**

5. **输出摘要**
   ```
   ✓ 同步完成：推送 {N}，拉取 {M}，冲突 {K} 个（已生成副本）
   冲突文件：
     - wiki/entities/Claude Code (Conflicted copy feishu 20260508-1030).md
   ```

---

## 工作流 5：status

**目的**：展示当前同步状态，不做任何修改。

### 步骤

1. 读取状态文件
2. 扫描本地文件，计算 hash
3. 对已映射文件查询飞书 revision（`doc_fetch` scope="outline" 获取 revision_id 即可）
4. 输出分类列表：

```
📋 同步状态（vault: /path/to/vault → 飞书 space: xxx）
  模式：bidirectional | 上次同步：2026-05-08T10:00:00Z

本地新增（未推送）：
  + wiki/entities/NewPage.md

本地已变更（需推送）：
  ~ wiki/entities/Obsidian.md (hash: abc → def)

飞书已变更（需拉取）：
  ~ wiki/sources/xxx.md (revision 3 → 5)

冲突（两侧都有改动）：
  ! wiki/entities/Claude Code.md

已同步（无变更）：共 {N} 个文件
```

---

## 重要约定

### Wikilink 处理
推送前**必须**将 `[[wikilinks]]` 转为纯文本：
```bash
cat file.md | bash ~/.claude/skills/obsidian-feishu-wikisync/scripts/strip-wikilinks.sh
```
规则：`[[X|Y]]` → `Y`，`[[X#heading]]` → `X`，`[[X]]` → `X`

### 三层架构（必须严格遵循）
飞书 Wiki 结构必须完全还原 Karpathy llm-wiki 三层架构的层级关系：
- **Raw 层**（`raw/`）和 **Wiki 层**（`wiki/`）是并列的顶级目录
- `entities/`、`topics/`、`sources/`、`synthesis/` 必须在 `wiki/` 下面，不能提升到与 `raw/` 同级
- `articles/`、`notes/` 等必须在 `raw/` 下面
- **Schema 层**文件（index.md、log.md、purpose.md 等）在根节点下，与 `wiki/` 和 `raw/` 同级
- 绝不能把不同层的子目录混到同一层级

### 目录映射
- 本地目录层级 = 飞书 wiki 节点树层级（严格一一对应）
- 目录本身映射为 wiki 节点（无内容），用于承载子页面
- mappings 中目录路径以 `/` 结尾，如 `"wiki/entities/": {node_token: "..."}`

### 排除规则
以下路径不参与同步：
- `.obsidian/` 目录
- `.feishu-sync.json` 文件
- 以 `.` 开头的隐藏文件/目录
- `(Conflicted copy` 开头的冲突副本文件（避免推送冲突文件到飞书）

### 飞书 Markdown 兼容
- **push 时**：标准 markdown 直接写入（飞书 doc_write 支持）
- **pull 时**：飞书返回的 markdown 直接写入本地文件
- 飞书专有标签（`<lark-table>` 等）pull 时保留原样（Obsidian 不渲染但不破坏文件）

### 批量操作进度
- 文件数 > 5 时，每处理一个文件输出进度："⟳ 推送中 3/27 wiki/entities/Agent.md"
- 每完成一批（5个文件）输出小结，让用户知道进展
- 出错时立即报告但不中断，最后统一列出失败文件

### 错误处理
- 飞书 API 调用失败：报错并跳过该文件，继续处理其他文件
- 状态文件不存在：提示用户先运行 `init`
- 网络超时：重试一次，仍失败则跳过并报告

---

## 参考文档

详见 `references/` 目录：
- `feishu-mcp-api.md` — 飞书 MCP 工具调用速查表
- `conflict-examples.md` — 冲突文件命名与合并示例
