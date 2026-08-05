param([string]$SchoolId="example_escuela_tecnica",[switch]$Registry,[switch]$Frontend)
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Write-Host "=== SIGEN Beta ===" -ForegroundColor Cyan
Write-Host "Escuela: $SchoolId" -ForegroundColor Yellow
$backendJob = Start-Job -ScriptBlock { param($r,$s) Set-Location "$r\platform\backend"; $env:SCHOOL_CONFIG_PATH = "$r\config\schools\$s.yml"; python run.py } -ArgumentList $root, $SchoolId
Write-Host "[Backend] http://127.0.0.1:8001" -ForegroundColor Green
if ($Registry) { $rj = Start-Job -ScriptBlock { param($r) Set-Location "$r\central-registry"; python -m uvicorn app.main:app --port 8100 } -ArgumentList $root; Write-Host "[Registry] http://127.0.0.1:8100" -ForegroundColor Green }
if ($Frontend) { $fj = Start-Job -ScriptBlock { param($r) Set-Location "$r\platform\frontend"; node app.js } -ArgumentList $root; Write-Host "[Frontend] http://localhost:3000" -ForegroundColor Green }
Write-Host "`nPresione Enter para detener..."
Read-Host
Get-Job | Stop-Job | Remove-Job
