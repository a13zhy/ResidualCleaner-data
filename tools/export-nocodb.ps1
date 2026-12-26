#requires -version 7
<#
  从 NocoDB 拉取「残留清理者」的公开数据，生成 GitHub 上的只读快照。
  导出：评价/论坛、功能应用、主页配置，以及客户端要用的站内信、账号花名册、封禁名单。
  授权码、试用两张表含核销凭据，仍然不导出；找回申请类正文会打码。
#>
param(
  [string]$OutDir = (Join-Path $PSScriptRoot '..'),
  [string]$Token = $env:NOCODB_TOKEN
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($Token)) { throw 'NOCODB_TOKEN 未设置' }

$Api = 'https://app.nocodb.com/api'
$Headers = @{ 'xc-token' = $Token }
$Utf8 = New-Object System.Text.UTF8Encoding($false)

function Fetch-All([string]$TableId) {
  $rows = @()
  $offset = 0
  while ($true) {
    $url = "$Api/v2/tables/$TableId/records?limit=200&offset=$offset"
    $res = Invoke-RestMethod -Uri $url -Headers $Headers -TimeoutSec 60
    if ($null -ne $res.list) { $rows += $res.list }
    if ($null -eq $res.list -or $res.list.Count -eq 0) { break }
    if ($res.pageInfo.isLastPage) { break }
    $offset += $res.list.Count
    if ($offset -gt 20000) { break }
  }
  return $rows
}

function Write-Snapshot($obj, [string]$name) {
  $path = Join-Path $OutDir $name
  $json = $obj | ConvertTo-Json -Depth 8 -Compress
  [System.IO.File]::WriteAllText($path, $json, $Utf8)
  "wrote $name  $($json.Length) chars"
}

$stamp = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')

# 评价 / 论坛：剔除「联系方式」，该列是本机填写的外部联系方式，不公开。
$reviews = Fetch-All 'mqqzp4kgr3m1srz'
$clean = foreach ($r in $reviews) {
  $o = [ordered]@{}
  foreach ($p in $r.PSObject.Properties) {
    if ($p.Name -eq '联系方式') { continue }
    $o[$p.Name] = $p.Value
  }
  [pscustomobject]$o
}
Write-Snapshot ([ordered]@{
    updated = $stamp
    source  = 'nocodb:mqqzp4kgr3m1srz'
    count   = @($clean).Count
    rows    = @($clean)
  }) 'reviews.json'

$apps = Fetch-All 'msxa7znttz5bj04'
Write-Snapshot ([ordered]@{
    updated = $stamp
    source  = 'nocodb:msxa7znttz5bj04'
    count   = @($apps).Count
    rows    = @($apps)
  }) 'apps.json'

$conf = Fetch-All 'mwj68y6ymj7vm7m'
Write-Snapshot ([ordered]@{
    updated = $stamp
    source  = 'nocodb:mwj68y6ymj7vm7m'
    count   = @($conf).Count
    rows    = @($conf)
  }) 'config.json'

function Key-Of([string]$name) {
  if ([string]::IsNullOrWhiteSpace($name)) { return '' }
  if ($name -eq '*') { return '*' }
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($name.Trim().ToLowerInvariant())
  $hash = [System.Security.Cryptography.SHA256]::HashData($bytes)
  return [System.Convert]::ToHexString($hash).ToLowerInvariant()
}

# 手机号、QQ 这类长数字串在公开快照里打码，避免把用户或作者的联系方式带上公网。
function Mask-Contact([string]$text) {
  if ([string]::IsNullOrEmpty($text)) { return $text }
  return [regex]::Replace($text, '\d{7,}', '［号码已隐藏］')
}

# 站内信：用户名换成哈希键；找回申请/申诉的正文只留标题，正文打码。
$mail = Fetch-All 'mijstzc1lr6kjky'
$mailClean = foreach ($m in $mail) {
  $o = [ordered]@{}
  foreach ($p in $m.PSObject.Properties) {
    switch ($p.Name) {
      '用户' { $o['用户'] = Key-Of ([string]$p.Value) }
      '正文' {
        if (@('找回申请', '申诉') -contains $m.类型) { $o[$p.Name] = '（内容仅管理员可见）' }
        else { $o[$p.Name] = Mask-Contact ([string]$p.Value) }
      }
      default { $o[$p.Name] = $p.Value }
    }
  }
  [pscustomobject]$o
}
Write-Snapshot ([ordered]@{
    updated = $stamp
    source  = 'nocodb:mijstzc1lr6kjky'
    count   = @($mailClean).Count
    rows    = @($mailClean)
  }) 'mail.json'

# 账号花名册：只给「用户名哈希 + 盐 + 哈希 + 管理员 + 创建时间」，真实用户名不上公网。
$accounts = Fetch-All 'me73dsi4vhmpdek'
$accClean = foreach ($a in $accounts) {
  [pscustomobject][ordered]@{
    Id       = $a.Id
    名称哈希 = Key-Of ([string]$a.用户名)
    盐       = $a.盐
    哈希     = $a.哈希
    管理员   = $a.管理员
    创建时间 = $a.创建时间
  }
}
Write-Snapshot ([ordered]@{
    updated = $stamp
    source  = 'nocodb:me73dsi4vhmpdek'
    count   = @($accClean).Count
    rows    = @($accClean)
  }) 'accounts.json'

# 封禁名单：用户名同样换成哈希键。
$bans = Fetch-All 'mi1cnrf84vzf1bs'
$banClean = foreach ($b in $bans) {
  [pscustomobject][ordered]@{
    Id       = $b.Id
    用户     = Key-Of ([string]$b.用户)
    状态     = $b.状态
    原因     = $b.原因
    解封时间 = $b.解封时间
    CreatedAt = $b.CreatedAt
  }
}
Write-Snapshot ([ordered]@{
    updated = $stamp
    source  = 'nocodb:mi1cnrf84vzf1bs'
    count   = @($banClean).Count
    rows    = @($banClean)
  }) 'bans.json'