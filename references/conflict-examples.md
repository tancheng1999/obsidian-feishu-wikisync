# 冲突文件命名与合并示例

## 冲突副本命名规则

当双向同步检测到本地和飞书都修改了同一文件时，生成冲突副本：

```
{原文件名} (Conflicted copy feishu {YYYYMMDD-HHmm}).md
```

### 示例

| 原文件 | 冲突副本 |
|--------|----------|
| `Obsidian.md` | `Obsidian (Conflicted copy feishu 20260508-1430).md` |
| `Claude Code.md` | `Claude Code (Conflicted copy feishu 20260508-1430).md` |
| `wiki/entities/AI.md` | `wiki/entities/AI (Conflicted copy feishu 20260508-1430).md` |

**规则**：
- 冲突副本保存在与原文件相同的目录
- 冲突副本保存的是**本地版本**
- 原文件被覆盖为**飞书版本**（Last-Write-Wins）
- 冲突副本不会被推送到飞书（排除规则中含 "Conflicted copy"）

---

## 冲突检测条件

双侧都变更 = 同时满足以下两个条件：
1. 本地文件 hash ≠ mappings 中的 `last_hash`
2. 飞书 `revision_id` > mappings 中的 `feishu_revision`

---

## 自动合并尝试（简化三路合并）

在生成冲突副本前，先尝试自动合并：

### 可自动合并的情况
```
Base（上次同步版本）:
  Line 1: Hello
  Line 2: World
  Line 3: End

Local 修改:
  Line 1: Hello
  Line 2: World Modified Locally
  Line 3: End

Feishu 修改:
  Line 1: Hello Feishu
  Line 2: World
  Line 3: End

合并结果（无冲突，不同行修改）:
  Line 1: Hello Feishu
  Line 2: World Modified Locally
  Line 3: End
```

### 无法自动合并的情况（生成冲突副本）
```
Base:
  Line 1: Hello
  Line 2: World

Local:
  Line 1: Hello Local Version
  Line 2: World

Feishu:
  Line 1: Hello Feishu Version
  Line 2: World

→ 同一行被两侧修改，无法自动合并
→ 原文件 = 飞书版本
→ 冲突副本 = 本地版本
```

---

## 用户手动合并流程

冲突发生后，用户需要：

1. 打开原文件（飞书版本）和冲突副本（本地版本）
2. 对比差异，手动合并
3. 将合并结果保存到原文件
4. 删除冲突副本
5. 运行 `push` 将合并结果推送回飞书

---

## 非 Markdown 文件的冲突处理

如果未来扩展支持非 md 文件（图片、PDF 等）：
- 不尝试合并
- 直接 Last-Write-Wins（飞书版本覆盖本地）
- 本地版本保存为冲突副本
- 提示用户手动选择保留哪个版本
