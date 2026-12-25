# 残留清理者 · 只读数据快照

这个仓库是 [残留清理者 ResidualCleaner](https://github.com/a13zhy/ResidualCleaner) 的云端只读数据。客户端打开评价区、主页公告、功能应用时读这里的 JSON，不再直连数据库。

## 文件

| 文件 | 内容 | 来源 |
|---|---|---|
| `reviews.json` | 评价与论坛帖、回复 | NocoDB 表 `mqqzp4kgr3m1srz` |
| `apps.json` | 功能应用上架清单 | NocoDB 表 `msxa7znttz5bj04` |
| `config.json` | 主页公告 / 轮播 / 品牌卡片 | NocoDB 表 `mwj68y6ymj7vm7m` |

每个文件的结构一致：

```json
{
  "updated": "2026-12-25T14:23:16Z",
  "source": "nocodb:mqqzp4kgr3m1srz",
  "count": 598,
  "rows": [ ... ]
}
```

字段名沿用 NocoDB 的中文列名，客户端直接按列名取值。

## 同步方式

`.github/workflows/sync.yml` 每 2 小时跑一次（也可手动 `workflow_dispatch`），用仓库 secret `NOCODB_TOKEN` 调 NocoDB 接口，导出后自动提交。改本地脚本 `tools/export-nocodb.ps1` 可调整导出范围。

不上传的字段：评价表的「联系方式」。账号、授权码、封禁、试用、站内信这些含敏感字段的表不在此仓库导出。

## 客户端怎么用

- 读：`https://cdn.jsdelivr.net/gh/a13zhy/ResidualCleaner-data@main/reviews.json`，失败依次回落 Fastly、raw.githubusercontent、加速镜像，最后回落原接口与本机缓存。
- 写：仍走原接口，不经过本仓库。

## 手动同步

```powershell
$env:NOCODB_TOKEN = '<token>'
pwsh ./tools/export-nocodb.ps1 -OutDir .
```

生成后 `git add -A && git commit && git push` 即可。
