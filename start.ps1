# Z.ai account login validator — Windows launcher.
# Usage:  powershell -ExecutionPolicy Bypass -File .\start.ps1
# Downloads/updates a.mjs into %USERPROFILE%\zai-validator, starts Chrome/Edge with
# remote debugging on 127.0.0.1:9222 (reuses one if already running), then runs the tool.
$ErrorActionPreference = 'Stop'
$Raw  = if ($env:REPO_RAW) { $env:REPO_RAW } else { 'https://raw.githubusercontent.com/karatinaphakla-code/zai-validator/refs/heads/main' }
$Work = if ($env:WORK) { $env:WORK } else { Join-Path $env:USERPROFILE 'zai-validator' }
New-Item -ItemType Directory -Force -Path $Work | Out-Null
Set-Location $Work
$tool = Join-Path $Work 'a.mjs'

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node 22+ is required (https://nodejs.org)' }

Write-Host '[start] downloading latest a.mjs ...'
$tmpTool = Join-Path $Work 'a.new.mjs'  # keep .mjs extension so `node --check` parses it as an ES module
Invoke-WebRequest -UseBasicParsing -Uri "$Raw/a.mjs?ts=$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())" -OutFile $tmpTool
node --check $tmpTool
if ($LASTEXITCODE -ne 0) { Remove-Item -Force $tmpTool -ErrorAction SilentlyContinue; throw 'downloaded a.mjs failed syntax check' }
Move-Item -Force $tmpTool $tool

function Test-Cdp {
  try { Invoke-WebRequest -UseBasicParsing -TimeoutSec 2 'http://127.0.0.1:9222/json/version' | Out-Null; return $true } catch { return $false }
}

if (Test-Cdp) {
  Write-Host '[start] reusing Chrome/Edge already listening on port 9222'
} else {
  $cands = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
  )
  $browser = $cands | Where-Object { Test-Path $_ } | Select-Object -First 1
  if (-not $browser) { throw 'Chrome or Edge not found' }
  $prof = Join-Path $Work 'chrome-profile'
  Write-Host "[start] starting $browser with remote debugging on port 9222 ..."
  Start-Process -FilePath $browser -ArgumentList @(
    '--remote-debugging-port=9222', "--user-data-dir=$prof",
    '--no-first-run', '--no-default-browser-check', '--window-size=1280,860', 'about:blank'
  ) | Out-Null
  for ($i = 0; $i -lt 60 -and -not (Test-Cdp); $i++) { Start-Sleep -Milliseconds 250 }
  if (-not (Test-Cdp)) { throw 'Browser did not open CDP on port 9222' }
}

Write-Host "[start] work dir: $Work"
node $tool
