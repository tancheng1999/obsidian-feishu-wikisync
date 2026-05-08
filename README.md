# Obsidian-Feishu-WikiSync

一个 Claude Code skill，将 Obsidian 本地知识库与飞书 Wiki 双向同步，保留目录层级为 wiki 节点树。

## 功能

- 将本地 markdown 文件推送到飞书知识库（基于内容 hash 增量同步）
- 从飞书拉取变更回本地
- 双向同步 + 冲突检测，自动生成冲突副本
- 推送前自动将 `[[wikilinks]]` 转为纯文本（飞书不渲染 wikilink）
- 严格遵循 Karpathy llm-wiki 三层架构（Raw / Wiki / Schema）

## 三种同步模式

| 模式 | 说明 |
|------|------|
| **push-only** | 本地为 source of truth，只推送到飞书 |
| **pull-only** | 飞书为 source of truth，只拉取到本地 |
| **bidirectional** | 双向同步，冲突时生成副本 |

## 安装

1. 复制到 Claude Code skills 目录：

```bash
cp -r obsidian-feishu-sync/ ~/.claude/skills/obsidian-feishu-wikisync/
chmod +x ~/.claude/skills/obsidian-feishu-wikisync/scripts/*.sh
```

2. 重启 Claude Code

3. 验证：输入 `/obsidian-feishu-wikisync`，出现在 skill 列表中即安装成功

## 前置条件

- [Claude Code](https://docs.anthropic.com/en/docs/claude-code)
- [feishu-mcp-pro](https://github.com/nicepkg/feishu-mcp) MCP 插件，已完成 OAuth 授权
- `perl`、`jq`、`md5`（macOS 自带）

## 使用方法

```
/obsidian-feishu-wikisync init      # 首次配置：选择飞书空间、同步模式、创建根节点
/obsidian-feishu-wikisync push      # 推送本地变更到飞书
/obsidian-feishu-wikisync pull      # 从飞书拉取变更到本地
/obsidian-feishu-wikisync sync      # 双向同步
/obsidian-feishu-wikisync status    # 查看同步状态（只读）
```

## 项目结构

```
├── SKILL.md                  # 核心工作流定义（frontmatter + 5 个 workflow）
├── scripts/
│   ├── strip-wikilinks.sh    # [[wikilinks]] 转纯文本
│   ├── hash-file.sh          # 跨平台 MD5 计算
│   └── state.sh              # 读写 .feishu-sync.json 状态文件
├── references/
│   ├── feishu-mcp-api.md     # 飞书 MCP 工具调用速查表
│   └── conflict-examples.md  # 冲突副本命名规则与合并示例
├── .gitignore
└── README.md
```

## 核心原理

- **变更检测**：MD5 hash（本地）+ `revision_id`（飞书）
- **重命名检测**：消失文件与新增文件 hash 相同 → 识别为重命名
- **冲突处理**：尝试逐行合并，失败则生成冲突副本
- **删除处理**：飞书无删除 API，改为移动到归档节点
- **状态文件**：`.feishu-sync.json` 存于 vault 根目录，记录所有映射关系

## License

MIT
