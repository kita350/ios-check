# Запуск проверки в Safari iPhone из любого чата Claude:
#   & C:\Projects\ios-check\run.ps1 -Url https://vard.skiyar-templates.workers.dev -Out C:\path\ios-check-out
# Ждёт окончания (~5-8 мин) и скачивает video.mp4 + кадры в -Out.
#   -Mode touch (по умолчанию) — настоящие касания XCUITest: -Swipes 40 -Px 60 -Speed 120 -Pause 0.6 (медленный свайп без инерции)
#   -Mode js — прокрутка скриптом через safaridriver (быстрее, без касаний)
param(
  [Parameter(Mandatory)][string]$Url,
  [string]$Out = (Join-Path $env:TEMP "ios-check-$(Get-Date -Format yyyyMMdd-HHmmss)"),
  [string]$Device = "iPhone 16",
  [int]$Swipes = 10,
  [int]$Wait = 6,
  [ValidateSet("touch","js")][string]$Mode = "touch",
  [int]$Px = 60,
  [int]$Speed = 120,
  [double]$Pause = 0.6
)
$repo = "kita350/ios-check"
$before = (gh run list -R $repo -w ios-check.yml -L 1 --json databaseId -q ".[0].databaseId") 2>$null
gh workflow run ios-check.yml -R $repo -f url=$Url -f device=$Device -f swipes=$Swipes -f wait=$Wait -f mode=$Mode -f px=$Px -f speed=$Speed -f pause=$Pause | Out-Null
$id = $null
for ($i = 0; $i -lt 30 -and -not $id; $i++) {
  Start-Sleep 4
  $last = gh run list -R $repo -w ios-check.yml -L 1 --json databaseId -q ".[0].databaseId"
  if ($last -and $last -ne $before) { $id = $last }
}
if (-not $id) { throw "Запуск не появился в GitHub Actions" }
Write-Host "run $id — жду..."
gh run watch $id -R $repo --exit-status --interval 20 | Out-Null
$ok = $LASTEXITCODE -eq 0
New-Item -ItemType Directory -Force $Out | Out-Null
gh run download $id -R $repo -n ios-check -D $Out
Write-Host ("{0}: {1}" -f $(if ($ok) { "OK" } else { "ОШИБКА (см. log.txt)" }), $Out)
Write-Host "https://github.com/$repo/actions/runs/$id"
