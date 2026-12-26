# Try the team skills on this PC, with a pretend team. Nothing goes on the internet.
#   try-it.ps1             install the demo
#   try-it.ps1 -Uninstall  take it out of Claude Code (then delete the team-skills-demo folder yourself)
param([switch]$Uninstall)
$ErrorActionPreference = "Stop"
$demo = Join-Path $HOME "team-skills-demo"
$claude = (Get-Command claude -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $claude) {
    $claude = Get-ChildItem "$env:LOCALAPPDATA\Claude-Data\*\claude-code\*\*\claude.exe", "$env:APPDATA\Claude\claude-code\*\claude.exe" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $claude) { throw "Claude Code was not found on this PC." }
function Invoke-Claude { & $claude plugin @args; if ($LASTEXITCODE) { throw "Claude Code stopped with an error (see above)." } }

if ($Uninstall) {
    Invoke-Claude marketplace remove shared-skills
    Write-Host "Removed from Claude Code. You can now delete the folder $demo" -ForegroundColor Green
    return
}
$git = (Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $git) { throw "Git is missing. Run: winget install Git.Git   then open a new PowerShell window." }
$bash = Join-Path (Split-Path (Split-Path $git)) "bin\bash.exe"
if (-not (Test-Path $bash)) { $bash = "$env:ProgramFiles\Git\bin\bash.exe" }
& $bash "$PSScriptRoot/setup.sh" $demo
if ($LASTEXITCODE) { throw "The demo was not built (see above)." }
Invoke-Claude marketplace add "$demo\installed"
Invoke-Claude install team@shared-skills
Write-Host "`nReady. Open a NEW Claude Code session and type:  /team:review-proposals" -ForegroundColor Green
