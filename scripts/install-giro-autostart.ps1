$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$composeFile = Join-Path $repoRoot 'docker-compose.yml'
$dockerDesktop = Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'

if (-not (Test-Path $composeFile)) {
    throw "docker-compose.yml não encontrado em $repoRoot"
}
if (-not (Test-Path $dockerDesktop)) {
    throw "Docker Desktop não encontrado em $dockerDesktop"
}

$taskName = 'Giro API e Cloudflare Tunnel'
$taskCommand = "Start-Process -FilePath '$dockerDesktop'; Start-Sleep -Seconds 30; Set-Location '$repoRoot'; `$envFile = Join-Path '$repoRoot' '.env'; `$hasTunnelCredentials = Test-Path `$envFile; if (`$hasTunnelCredentials) { `$hasTunnelCredentials = Select-String -Path `$envFile -Pattern '^CLOUDFLARED_CREDENTIALS=.+`$' -Quiet }; if (`$hasTunnelCredentials) { docker compose --profile tunnel up -d giro-api cloudflared } else { docker compose up -d giro-api }"
$encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($taskCommand))
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $encodedCommand"
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERDOMAIN\$env:USERNAME
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -RestartCount 5 -RestartInterval (New-TimeSpan -Minutes 1)

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Description 'Inicia Docker Desktop e sobe a API Giro e o Cloudflare Tunnel após o login.' -Force | Out-Null
Write-Output "Tarefa '$taskName' instalada para iniciar Docker e serviços no login."
