# For the supervisor, once per company: fills the company's own private repository with the starting skills.
#   irm https://raw.githubusercontent.com/ayoubmep/Shared-skills/main/new-company.ps1 | iex
# First create an EMPTY PRIVATE repository on GitHub (no README, no license).
& {
  try {
    $ErrorActionPreference = "Stop"
    $template = if ($env:SHARED_SKILLS_TEMPLATE) { $env:SHARED_SKILLS_TEMPLATE } else { "https://github.com/ayoubmep/Shared-skills.git" }
    function Get-Answer($Preset, $Question) { if ($Preset) { $Preset } else { (Read-Host $Question).Trim() } }
    function Stop-Setup($Why) { throw "STOP: $Why" }

    if (-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) {
        Stop-Setup "Git is missing. Run: winget install Git.Git   then open a new PowerShell window."
    }
    $repo = (Get-Answer $env:SHARED_SKILLS_REPO "Address of the company's empty private repository (https://github.com/COMPANY/REPO)").TrimEnd("/")
    if ($repo -notmatch '^https?://[\w.:-]+/[\w./-]+$') { Stop-Setup "that is not a repository address." }
    $company = Get-Answer $env:SHARED_SKILLS_COMPANY "Company name"
    $name = Get-Answer $env:SHARED_SKILLS_NAME "Supervisor's name"
    $email = Get-Answer $env:SHARED_SKILLS_EMAIL "Supervisor's email (the one of their GitHub account)"
    if (-not $company -or -not $name) { Stop-Setup "the company and the supervisor need a name." }
    if ($email -notmatch '^[\w.+-]+@[\w-]+(\.[\w-]+)+$') { Stop-Setup "that is not an email address." }

    # A stranger must not be able to see it. GitHub answers 404 for a private repository.
    if ($repo -match '^https://github\.com/([^/]+/[^/]+?)(\.git)?$') {
        $public = $false
        try { $null = Invoke-WebRequest -UseBasicParsing -Method Head "https://github.com/$($Matches[1])"; $public = $true } catch { }
        if ($public) { Stop-Setup "this repository is PUBLIC. Make it private on GitHub (Settings, General, Danger Zone), then start again." }
    }
    # Opens the GitHub sign-in page the first time.
    $refs = git ls-remote $repo
    if ($LASTEXITCODE) { Stop-Setup "the repository cannot be opened with your GitHub account." }
    if ($refs) { Stop-Setup "the repository is not empty. Nothing was changed." }

    $work = Join-Path ([IO.Path]::GetTempPath()) ("shared-skills-" + [guid]::NewGuid().ToString("N"))
    git clone -q --depth 1 -c core.autocrlf=false $template "$work\template"
    if ($LASTEXITCODE) { Stop-Setup "the template could not be downloaded." }
    $new = New-Item -ItemType Directory "$work\company"
    foreach ($item in ".claude-plugin", ".gitattributes", ".github", "blocked-words.txt", "plugins", "tests") {
        Copy-Item -LiteralPath "$work\template\$item" -Destination $new -Recurse -Force
    }
    Copy-Item "$work\template\company\README.md" $new

    $utf8 = New-Object Text.UTF8Encoding $false
    function Edit-File($Path, $Old, $New) {
        $text = [IO.File]::ReadAllText("$root\$Path")
        if (-not $text.Contains($Old)) { Stop-Setup "the template changed: $Path" }
        [IO.File]::WriteAllText("$root\$Path", $text.Replace($Old, $New), $utf8)
    }
    $root = $new.FullName
    $json = ($company | ConvertTo-Json).Trim('"')
    Edit-File ".claude-plugin\marketplace.json" "Your company" $json
    Edit-File "plugins\team\.claude-plugin\plugin.json" "Your company" $json
    Edit-File "plugins\team\team.conf" 'REPO_URL=""' "REPO_URL=`"$repo`""
    Edit-File "plugins\team\team.conf" 'SUPERVISORS=""' "SUPERVISORS=`"$email`""
    Edit-File "README.md" "{{COMPANY}}" $company
    Edit-File "README.md" "{{REPO}}" $repo

    git -c init.defaultBranch=main init -q $root
    git -C $root add -A
    git -C $root -c "user.name=$name" -c "user.email=$email" commit -q -m "First version of the shared skills"
    if ($LASTEXITCODE) { Stop-Setup "the first version could not be saved." }
    git -C $root push -q $repo main
    if ($LASTEXITCODE) { Stop-Setup "GitHub refused the first version (see above). Nothing was published." }

    Write-Host "`nReady: $repo" -ForegroundColor Green
    Write-Host "1. On GitHub, invite each team member (Settings, Collaborators) with write access."
    Write-Host "2. On each computer, including yours, run this and give the address above:"
    Write-Host "   irm https://raw.githubusercontent.com/ayoubmep/Shared-skills/main/install.ps1 | iex"
  } catch { Write-Host "`n$_" -ForegroundColor Yellow }
}
