param([ValidateSet('Start','Stop','Status')][string]$Action = 'Status')
$ErrorActionPreference = 'Stop'
$projectRoot = $PSScriptRoot
$serverScript = Join-Path $projectRoot 'dashboard.py'
$pidFile = Join-Path $projectRoot 'data/server.pid'
$serverProcesses = @(Get-CimInstance Win32_Process | Where-Object {
    $_.Name -like 'python*' -and $_.CommandLine -like "*$serverScript*serve*"
})
if ($Action -eq 'Status') {
    if ($serverProcesses.Count) { Write-Output "Kindle Desk is running (PID $($serverProcesses.ProcessId -join ', ')): http://localhost:8080" }
    else { Write-Output 'Kindle Desk is stopped. Run: .\server.ps1 Start' }
    exit
}
if ($Action -eq 'Stop') {
    $serverProcesses | ForEach-Object { Stop-Process -Id $_.ProcessId -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $pidFile -ErrorAction SilentlyContinue
    Write-Output 'Kindle Desk stopped.'
    exit
}
if ($serverProcesses.Count) { Write-Output 'Kindle Desk is already running.'; exit }
$pythonPath = Join-Path $projectRoot '.venv/Scripts/python.exe'
if (-not (Test-Path -LiteralPath $pythonPath)) { throw 'Create .venv and install requirements.txt first.' }
New-Item -ItemType Directory -Force (Join-Path $projectRoot 'data') | Out-Null
$process = Start-Process -FilePath $pythonPath -ArgumentList @('-u',"`"$serverScript`"",'serve','--bind','0.0.0.0') -WorkingDirectory $projectRoot -WindowStyle Hidden -RedirectStandardOutput (Join-Path $projectRoot 'data/server.stdout.log') -RedirectStandardError (Join-Path $projectRoot 'data/server.stderr.log') -PassThru
Set-Content -LiteralPath $pidFile -Value $process.Id
Start-Sleep -Seconds 1
if ($process.HasExited) { throw 'Server exited. Check data/server.stderr.log for details.' }
Write-Output "Kindle Desk started in the background: http://localhost:8080 (PID $($process.Id)). Keep this PC awake for live data."
