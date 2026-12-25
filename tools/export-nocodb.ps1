#requires -version 7
<#
  从 NocoDB 拉取「残留清理者」的公开数据，生成 GitHub 上的只读快照。
  只导出三张公开表：评价/论坛、功能应用、主页配置。
  账号、授权码、封禁、试用、站内信含敏感字段，不在此导出。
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
