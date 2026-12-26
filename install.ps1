# For each team member: installs or updates the company's shared skills in Claude Code. Safe to run again.
#   irm https://raw.githubusercontent.com/ayoubmep/Shared-skills/main/install.ps1 | iex
# It asks for the address of the company's private repository.
& {
    $ErrorActionPreference = "Stop"
    $name = "shared-skills"

    if (-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) {
        Write-Host "Git is missing. Run this, open a new PowerShell window, then start again:" -ForegroundColor Yellow
        Write-Host "  winget install Git.Git"
        return
    }
    $claude = (Get-Command claude -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    if (-not $claude) {
        # the copy that the Claude desktop app keeps for its Code tab
        $claude = Get-ChildItem "$env:LOCALAPPDATA\Claude-Data\*\claude-code\*\*\claude.exe",
            "$env:APPDATA\Claude\claude-code\*\claude.exe",
            "$env:LOCALAPPDATA\Packages\Claude_*\LocalCache\Roaming\Claude\claude-code\*\claude.exe",
            "$env:LOCALAPPDATA\Packages\Claude_*\LocalCache\Local\Claude-Data\*\claude-code\*\*\claude.exe" -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
    }
    if (-not $claude) {
        Write-Host "Claude Code was not found. Open the Code tab in the Claude desktop app once, then start again." -ForegroundColor Yellow
        return
    }
    $repo = $env:SHARED_SKILLS_REPO
    if (-not $repo) { $repo = Read-Host "Address of your company's skills repository (https://github.com/COMPANY/REPO)" }
    $repo = $repo.Trim().TrimEnd("/")
    if ($repo -notmatch '^https?://[\w.:-]+/[\w./-]+$') { Write-Host "That is not a repository address." -ForegroundColor Yellow; return }
    # Opens the GitHub sign-in page the first time.
    $refs = git ls-remote --heads $repo
    if ($LASTEXITCODE) { Write-Host "This repository cannot be opened. Ask the supervisor to invite your GitHub account, and accept the invitation." -ForegroundColor Yellow; return }
    if (-not $refs) { Write-Host "This repository is still empty. The supervisor must run new-company.ps1 first." -ForegroundColor Yellow; return }

    function Invoke-Plugin { & $claude plugin @args; if ($LASTEXITCODE) { throw "Claude Code stopped with an error (see above)." } }

    $known = (& $claude plugin marketplace list --json | Out-String)
    if ($known -match "`"name`"\s*:\s*`"$name`"") { Invoke-Plugin marketplace update $name } else { Invoke-Plugin marketplace add $repo }
    $have = (& $claude plugin list --json | Out-String)
    if ($have -match "team@$name") { Invoke-Plugin update "team@$name" } else { Invoke-Plugin install "team@$name" }

    # Receive approved changes automatically. Adds one line to the entry that Claude Code just wrote.
    $dir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME ".claude" }
    $file = Join-Path $dir "settings.json"
    $text = if (Test-Path $file) { [IO.File]::ReadAllText($file) } else { "" }
    $entry = [regex]"(`"$name`"\s*:\s*\{)(?!\s*`"autoUpdate`")"
    if ($entry.Matches($text).Count -eq 1) {
        $new = $entry.Replace($text, '$1 "autoUpdate": true,')
        try { $null = $new | ConvertFrom-Json; [IO.File]::WriteAllText($file, $new, (New-Object Text.UTF8Encoding $false)) }
        catch { Write-Host "Automatic updates were not turned on. Run this command again to update." -ForegroundColor Yellow }
    }
    Write-Host "`nReady. Open a NEW session in Claude Code." -ForegroundColor Green
    Write-Host "  Improve a skill:    /team:improve-skill"
    Write-Host "  Supervisor:         /team:review-proposals"
}
