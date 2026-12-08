# Запуск проверки в Safari iPhone из любого чата Claude:
#   & C:\Projects\ios-check\run.ps1 -Url https://vard.skiyar-templates.workers.dev -Out C:\path\ios-check-out
# Ждёт окончания (~5-15 мин) и скачивает video.mp4 + кадры в -Out.
#   -Mode touch (по умолчанию) — настоящие касания XCUITest: -Swipes 40 -Px 60 -Speed 120 -Pause 0.6 (медленный свайп без инерции)
#   -Mode js — прокрутка скриптом через safaridriver (быстрее, без касаний)
# Если GitHub не выдал мак (очередь) — сам перезапускает на запасном маке Intel (macos-15-intel).
param(
  [Parameter(Mandatory)][string]$Url,
  [string]$Out = (Join-Path $env:TEMP "ios-check-$(Get-Date -Format yyyyMMdd-HHmmss)"),
  [string]$Device = "iPhone 16",
  [int]$Swipes = 10,
  [int]$Wait = 6,
  [ValidateSet("touch","js")][string]$Mode = "touch",
  [int]$Px = 60,
  [int]$Speed = 120,
  [double]$Pause = 0.6,
  [string[]]$Runners = @("macos-15", "macos-15-intel")
)
$repo = "kita350/ios-check"

function Start-Check([string]$runner) {
  $before = (gh run list -R $repo -w ios-check.yml -L 1 --json databaseId -q ".[0].databaseId") 2>$null
  gh workflow run ios-check.yml -R $repo -f url=$Url -f device=$Device -f swipes=$Swipes -f wait=$Wait -f mode=$Mode -f px=$Px -f speed=$Speed -f pause=$Pause -f runner=$runner | Out-Null
  for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep 4
    $last = gh run list -R $repo -w ios-check.yml -L 1 --json databaseId -q ".[0].databaseId"
    if ($last -and $last -ne $before) { return $last }
  }
  throw "Запуск не появился в GitHub Actions"
}

foreach ($runner in $Runners) {
  $id = Start-Check $runner
  Write-Host "run $id ($runner) — жду..."
  # Ждём, пока машина возьмёт задачу; если 12 минут в очереди — отменяем и пробуем запасной мак
  $started = $false
  for ($i = 0; $i -lt 36; $i++) {
    $st = gh run view $id -R $repo --json status -q ".status"
    if ($st -notin @("queued", "waiting", "pending", "requested")) { $started = $true; break }
    Start-Sleep 20
  }
  if (-not $started) {
    Write-Host "мак $runner не выдан за 12 мин — отменяю, пробую следующий"
    gh run cancel $id -R $repo | Out-Null
    continue
  }
  gh run watch $id -R $repo --exit-status --interval 20 | Out-Null
  $ok = $LASTEXITCODE -eq 0
  $notAcquired = (gh run view $id -R $repo 2>&1 | Out-String) -match "not acquired"
  if ($notAcquired) { Write-Host "мак $runner не выдан — пробую следующий"; continue }
  New-Item -ItemType Directory -Force $Out | Out-Null
  gh run download $id -R $repo -n ios-check -D $Out
  Write-Host ("{0}: {1}" -f $(if ($ok) { "OK" } else { "ОШИБКА (см. log.txt)" }), $Out)
  Write-Host "https://github.com/$repo/actions/runs/$id"
  if (-not $ok) { exit 1 }
  exit 0
}
throw "Ни один мак GitHub не выдан — попробуйте позже"
