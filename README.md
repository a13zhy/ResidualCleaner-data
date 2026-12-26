# 残留清理者 · 只读数据快照

这个仓库是 [残留清理者 ResidualCleaner](https://github.com/a13zhy/ResidualCleaner) 的云端只读数据。客户端读评价、主页公告、站内信、账号花名册、封禁名单都走这里的 JSON（CDN，不消耗数据库额度），写操作才回原接口。

## 文件

| 文件 | 内容 | 来源 |
|---|---|---|
| `reviews.json` | 评价与论坛帖、回复 | NocoDB 表 `mqqzp4kgr3m1srz` |
| `apps.json` | 功能应用上架清单 | NocoDB 表 `msxa7znttz5bj04` |
| `config.json` | 主页公告 / 轮播 / 品牌卡片 | NocoDB 表 `mwj68y6ymj7vm7m` |
| `mail.json` | 站内信（系统通知、反馈回复） | NocoDB 表 `mijstzc1lr6kjky` |
| `accounts.json` | 账号花名册（用户名哈希 + 口令盐/哈希 + 管理员标记） | NocoDB 表 `me73dsi4vhmpdek` |
| `bans.json` | 封禁名单（用户名哈希 + 原因 + 解封时间） | NocoDB 表 `mi1cnrf84vzf1bs` |

每个文件的结构一致：

```json
{
  "updated": "2026-12-26T03:10:00Z",
  "source": "nocodb:mqqzp4kgr3m1srz",
  "count": 598,
  "rows": [ ... ]
}
```

字段名沿用 NocoDB 的中文列名，客户端直接按列名取值。

## 隐私处理

公开仓库不等于把用户信息摊开，导出脚本里做了三件事：

1. **用户名只存哈希**：`SHA256(小写去空格用户名)` 的十六进制，客户端用同一算法算键再比对，`accounts.json`、`mail.json`、`bans.json` 里都看不到真实用户名。
2. **联系方式打码**：站内信正文里 7 位以上的连续数字（手机号、QQ）替换为「［号码已隐藏］」；「找回申请」「申诉」类正文整体不外发。
3. **授权码、试用表不导出**：这两张表含核销凭据，只留在原库。

`accounts.json` 里的「哈希」是 PBKDF2-SHA256（12 万次迭代）+ 每账号独立盐的口令校验值，不能反推密码；但仍建议不要和其他网站共用同一个密码。

## 同步方式

`.github/workflows/sync.yml` 每 2 小时跑一次（也可手动 `workflow_dispatch`），用仓库 secret `NOCODB_TOKEN` 调 NocoDB 接口，导出后自动提交。改本地脚本 `tools/export-nocodb.ps1` 可调整导出范围。

## 客户端怎么用

- 读：`https://cdn.jsdelivr.net/gh/a13zhy/ResidualCleaner-data@main/reviews.json`，失败依次回落 Fastly、raw.githubusercontent、加速镜像，最后回落原接口与本机缓存。
- 写：仍走原接口；写不进去时先在客户端本地排队（`mail-outbox.json` / `accounts-outbox.json`），联网后自动补发，内容不会丢。

## 手动同步

```powershell
$env:NOCODB_TOKEN = '<token>'
pwsh ./tools/export-nocodb.ps1 -OutDir .
```

生成后 `git add -A && git commit && git push` 即可。
