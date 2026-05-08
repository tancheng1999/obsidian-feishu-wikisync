# 飞书 MCP 工具调用速查表

本文档列出 obsidian-feishu-wikisync skill 使用的飞书 MCP 工具及其关键参数。

---

## Wiki 操作

### wiki_list_spaces
列出所有可访问的 wiki 空间。
```
参数：无
返回：space_id, name, description
```

### wiki_list_nodes
列出 wiki 空间中的子节点。
```
参数：
  space_id (必填): Wiki 空间 ID
  parent_node_token (可选): 父节点 token，省略则列出根级节点
返回：node_token, obj_token, obj_type, title, has_child
```

### wiki_create_node
在 wiki 空间创建新页面节点。
```
参数：
  space_id (必填): Wiki 空间 ID
  title (必填): 页面标题
  parent_node_token (可选): 父节点 token，省略则创建在根级
  obj_type (可选): 对象类型，默认 "docx"
返回：node_token, obj_token
```

### wiki_get_node
获取节点信息（支持 wiki URL 或 node_token）。
```
参数：
  token (必填): Wiki 节点 token 或完整 wiki URL
返回：node_token, obj_token, obj_type, title, space_id, has_child, parent_node_token
```

### wiki_move_node
移动节点到不同位置（用于"归档"代替删除）。
```
参数：
  space_id (必填): 源 wiki 空间 ID
  node_token (必填): 要移动的节点 token
  target_parent_token (可选): 目标父节点 token
  target_space_id (可选): 目标空间 ID（默认同空间）
```

### wiki_rename_node
重命名节点。
```
参数：
  space_id (必填): Wiki 空间 ID
  node_token (必填): 节点 token
  title (必填): 新标题
```

---

## 文档操作

### doc_write
覆盖写入文档内容（破坏性，替换所有现有内容）。
```
参数：
  document_id (必填): 文档 ID（即 obj_token）
  markdown (必填): Markdown 内容
```

### doc_read
读取文档内容和元数据。
```
参数：
  document_id (必填): 文档 ID
返回：title, content (plain text), revision_id
```

### doc_fetch
高级文档读取，支持多种 scope。
```
参数：
  document_id (必填): 文档 ID
  scope (可选): full | outline | range | keyword | section
  detail (可选): minimal | with-ids | full
  format (可选): markdown | xml
  revision_id (可选): 固定到特定版本
返回：markdown 内容 + revision_id
```

**重要**：`revision_id` 用于检测飞书侧变更。当 `revision_id > feishu_revision`（状态文件记录值），说明飞书侧有更新。

### doc_create
创建新文档。
```
参数：
  title (必填): 文档标题
  markdown (可选): 初始内容
  folder_token (可选): 目标文件夹
返回：document_id
```

---

## 关键限制

| 限制 | 说明 |
|------|------|
| 无 wiki_delete_node | 飞书 MCP 不支持删除节点 → 改用 move_node 移到归档 |
| doc_write 是覆盖式 | 每次调用替换整个文档，不是追加 |
| revision_id 只增不减 | 用于版本比对，值越大说明越新 |
| wiki_list_nodes 不递归 | 只列一层子节点，需要逐层遍历获取完整树 |

---

## 典型调用序列

### 创建新页面并写入内容
```
1. wiki_create_node(space_id, title, parent_node_token) → 拿到 node_token
2. wiki_get_node(node_token) → 拿到 obj_token
3. doc_write(document_id=obj_token, markdown=内容)
```

### 检测飞书变更并拉取
```
1. doc_fetch(document_id=obj_token, scope="full") → 读 revision_id + 内容
2. 比对 revision_id > state.feishu_revision → 有变更
3. 将内容写入本地文件
4. 更新 state mappings
```

### 归档（代替删除）
```
1. wiki_move_node(space_id, node_token, target_parent_token=archive_node_token)
2. 从 mappings 中移除或标记 archived
```
