# twirl.ps1: helpers for bootstrap.ps1, dot-sourced (the Windows twin of
# twirl). ~/.hot-sauce.ps1 can use them too.
#
# Keep this file ASCII-only. Windows PowerShell 5.1 reads a file without a
# BOM as ANSI, and bootstrap.ps1 must still parse there before it re-launches
# itself in PowerShell 7. Symbols are built from [char] codes instead.

###############################################################################
# VARIABLES
###############################################################################

# $IsWindows doesn't exist in Windows PowerShell 5.1 (the "Desktop" edition).
$script:OnWindows = ($PSVersionTable.PSEdition -eq 'Desktop') -or ($IsWindows -eq $true)

$script:Glyph = @{
    Ok     = [string][char]0x2713   # check mark
    Down   = [string][char]0x2193   # arrow down
    Dot    = [string][char]0x25B8   # small triangle
    Star   = [string][char]0x2726   # four-pointed star
    Corner = [string][char]0x2514   # box corner
    Line   = [string][char]0x2500   # box line
    Ring   = [string][char]0x25CB   # circle
    Lemon  = [char]::ConvertFromUtf32(0x1F34B)
}

# The Windows lists that say which Mac item each line stands in for.
$script:WindowsLists = @('winget', 'msstore', 'scoop', 'uv', 'psmodules')

$script:ChapterCount = 0

# Things that failed to install. bootstrap.ps1 lists them at the end instead
# of stopping halfway, so one bad package doesn't block the rest.
$script:Failed = New-Object System.Collections.Generic.List[string]

###############################################################################
# Print Functions
###############################################################################

function Write-Title {
    param([Parameter(Mandatory)][string]$Text)
    Write-Host ''
    Write-Host ('{0}  {1}' -f $script:Glyph.Star, $Text)
    Write-Host ($script:Glyph.Corner + ($script:Glyph.Line * 53) + $script:Glyph.Ring)
}

function Write-Chapter {
    param([Parameter(Mandatory)][string]$Text)
    $script:ChapterCount++
    Write-Title -Text ('{0}. {1}' -f $script:ChapterCount, $Text)
}

function Write-Step {
    param([Parameter(Mandatory)][string]$Text)
    Write-Host ''
    Write-Host ('   {0} ' -f $script:Glyph.Dot) -ForegroundColor Red -NoNewline
    Write-Host $Text
}

function Write-Ok {
    param([Parameter(Mandatory)][string]$Text)
    Write-Host ('  [{0}] {1}' -f $script:Glyph.Ok, $Text) -ForegroundColor Green
}

# Something already done: dim, like slay's print_success_muted.
function Write-Skip {
    param([Parameter(Mandatory)][string]$Text)
    Write-Host ('  [{0}] {1}' -f $script:Glyph.Ok, $Text) -ForegroundColor DarkGray
}

function Write-Muted {
    param([Parameter(Mandatory)][string]$Text)
    Write-Host ('  {0}' -f $Text) -ForegroundColor DarkGray
}

function Write-Warn {
    param([Parameter(Mandatory)][string]$Text)
    Write-Host ('  [!] {0}' -f $Text) -ForegroundColor Yellow
}

function Write-Fail {
    param([Parameter(Mandatory)][string]$Text)
    Write-Host ('  [x] {0}' -f $Text) -ForegroundColor Red
}

# "  [v] Installing fd " and then Write-Installed or Add-Failure on the same line.
function Write-Installing {
    param([Parameter(Mandatory)][string]$Text)
    Write-Host ('  [{0}] {1} ' -f $script:Glyph.Down, $Text) -NoNewline
}

function Write-Installed {
    Write-Host ('{0} installed!' -f $script:Glyph.Ok) -ForegroundColor Green
}

# Remember something that failed, so bootstrap.ps1 can list it at the end.
function Add-Failure {
    param([Parameter(Mandatory)][string]$Item)
    Write-Host 'x failed' -ForegroundColor Red
    $script:Failed.Add($Item)
}

###############################################################################
# Swag lists
###############################################################################

# Entries of a swag list, without blank lines or comments (whole-line or
# trailing "# ..."): the same rules as swag_list in twirl. Copes with CRLF.
function Get-SwagList {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    foreach ($line in Get-Content -LiteralPath $Path) {
        $entry = ($line -split '#', 2)[0].Trim()
        if ($entry) { $entry }
    }
}

# "key::Name" -> Key and Name. Without "::Name" the name is the key, as with
# KEY and NAME in slay.
function Split-SwagEntry {
    param([Parameter(Mandatory)][string]$Entry)
    $parts = $Entry -split '::', 2
    $key = $parts[0].Trim()
    $name = $key
    if ($parts.Count -gt 1 -and $parts[1].Trim()) { $name = $parts[1].Trim() }
    [pscustomobject]@{ Key = $key; Name = $name }
}

# "bucket/name::command" from swag/windows/scoop -> Bucket, Name, Command and
# Id ("bucket/name"). No bucket means main; the command defaults to the name.
function Split-ScoopEntry {
    param([Parameter(Mandatory)][string]$Entry)
    $e = Split-SwagEntry -Entry $Entry
    $bucket = 'main'
    $name = $e.Key
    if ($e.Key -match '^([^/]+)/(.+)$') {
        $bucket = $Matches[1]
        $name = $Matches[2]
    }
    $command = $name
    if ($Entry -match '::') { $command = $e.Name }
    [pscustomobject]@{ Bucket = $bucket; Name = $name; Command = $command; Id = ('{0}/{1}' -f $bucket, $name) }
}

###############################################################################
# Parity with the Mac lists
###############################################################################

# Every item in the Mac lists as kind/name: brew/fd, cask/figma, app/409203825.
function Get-MacItem {
    param([Parameter(Mandatory)][string]$SwagDir)
    foreach ($kind in 'brew', 'cask', 'app') {
        $file = Join-Path $SwagDir ('{0}s' -f $kind)
        foreach ($entry in Get-SwagList -Path $file) {
            '{0}/{1}' -f $kind, (Split-SwagEntry -Entry $entry).Key
        }
    }
}

# The Mac items a Windows list line stands in for: the comma-separated
# kind/name items right after "mac:" in its comment. Only lines with an
# entry count, so a commented-out line maps nothing.
function Get-MacTag {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    $file = Split-Path -Leaf $Path
    $number = 0
    foreach ($line in Get-Content -LiteralPath $Path) {
        $number++
        $parts = $line -split '#', 2
        if ($parts.Count -lt 2 -or -not $parts[0].Trim()) { continue }
        $item = '(?:brew|cask|app)/[^\s,()]+'
        if ($parts[1] -match ('(?<![\w-])mac:\s*({0}(?:\s*,\s*{0})*)' -f $item)) {
            foreach ($tag in ($Matches[1] -split '\s*,\s*')) {
                [pscustomobject]@{ Tag = $tag; Entry = $parts[0].Trim(); File = $file; Line = $number }
            }
        }
    }
}

# swag/windows/not-ported: kind/name, and the reason from its comment.
function Get-NotPorted {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    foreach ($line in Get-Content -LiteralPath $Path) {
        $parts = $line -split '#', 2
        $entry = $parts[0].Trim()
        if (-not $entry) { continue }
        $reason = ''
        if ($parts.Count -gt 1) { $reason = $parts[1].Trim() }
        [pscustomobject]@{ Item = $entry; Reason = $reason }
    }
}

# Compare the Mac lists with swag/windows. Each list in the result should be
# empty:
#   Unmapped          Mac items with no Windows line and no not-ported reason
#   UnknownTags       "mac:" tags that name no Mac item (a typo, or the Mac
#                     item was removed)
#   UnknownNotPorted  not-ported items that aren't in the Mac lists
#   NoReason          not-ported items without a reason
#   Both              items that are installed and not-ported at once
function Get-ParityReport {
    param([Parameter(Mandatory)][string]$SwagDir)
    $windowsDir = Join-Path $SwagDir 'windows'
    $macItems = @(Get-MacItem -SwagDir $SwagDir)
    $tags = @(foreach ($list in $script:WindowsLists) { Get-MacTag -Path (Join-Path $windowsDir $list) })
    $notPorted = @(Get-NotPorted -Path (Join-Path $windowsDir 'not-ported'))

    $macSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    foreach ($i in $macItems) { [void]$macSet.Add($i) }
    $tagSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    foreach ($t in $tags) { [void]$tagSet.Add($t.Tag) }
    $notPortedSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    foreach ($n in $notPorted) { [void]$notPortedSet.Add($n.Item) }

    [pscustomobject]@{
        MacItems         = $macItems
        Unmapped         = @($macItems | Where-Object { -not $tagSet.Contains($_) -and -not $notPortedSet.Contains($_) })
        UnknownTags      = @($tags | Where-Object { -not $macSet.Contains($_.Tag) } | ForEach-Object { '{0} ({1}, line {2})' -f $_.Tag, $_.File, $_.Line })
        UnknownNotPorted = @($notPorted | Where-Object { -not $macSet.Contains($_.Item) } | ForEach-Object { $_.Item })
        NoReason         = @($notPorted | Where-Object { -not $_.Reason } | ForEach-Object { $_.Item })
        Both             = @($notPorted | Where-Object { $tagSet.Contains($_.Item) } | ForEach-Object { $_.Item })
    }
}

###############################################################################
# Paths and platform
###############################################################################

# Join path parts with this OS's separator.
function Join-SpartaPath {
    param([Parameter(Mandatory, ValueFromRemainingArguments)][string[]]$Part)
    [IO.Path]::Combine([string[]]$Part)
}

# "~\..." instead of "C:\Users\you\..." in messages.
function Format-HomePath {
    param([Parameter(Mandatory)][string]$Path)
    if ($HOME -and $Path.StartsWith($HOME, [StringComparison]::OrdinalIgnoreCase)) {
        return '~' + $Path.Substring($HOME.Length)
    }
    $Path
}

# Machine PATH, then user PATH (from the registry), then whatever this session
# added on top, each folder once. New installs aren't on PATH in a running
# session until it is read again: a classic Windows gotcha.
function Merge-PathList {
    param([string]$Machine, [string]$User, [string]$Current, [string]$Separator = ';')
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $folders = New-Object System.Collections.Generic.List[string]
    foreach ($list in @($Machine, $User, $Current)) {
        if (-not $list) { continue }
        foreach ($folder in $list.Split($Separator)) {
            $folder = $folder.Trim()
            if ($folder -and $seen.Add($folder.TrimEnd('\'))) { $folders.Add($folder) }
        }
    }
    $folders -join $Separator
}

function Sync-SessionPath {
    if (-not $script:OnWindows) { return }
    $env:Path = Merge-PathList -Machine ([Environment]::GetEnvironmentVariable('Path', 'Machine')) `
        -User ([Environment]::GetEnvironmentVariable('Path', 'User')) -Current $env:Path
}

# True in a "Run as administrator" window.
function Test-Elevated {
    if (-not $script:OnWindows) { return $false }
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Like `command -v`: a program or script on PATH, not a PowerShell alias or
# function of the same name.
function Test-CommandOnPath {
    param([Parameter(Mandatory)][string]$Name)
    [bool](Get-Command -Name $Name -CommandType Application, ExternalScript -ErrorAction SilentlyContinue)
}

# The execution policy a new PowerShell 7 window gets, which decides whether
# your profile may load: the first scope that sets one, ignoring this
# process's own (bootstrap.ps1 may run with -ExecutionPolicy Bypass).
function Get-SessionExecutionPolicy {
    param([object[]]$List = @(Get-ExecutionPolicy -List))
    foreach ($scope in 'MachinePolicy', 'UserPolicy', 'CurrentUser', 'LocalMachine') {
        $entry = $List | Where-Object { [string]$_.Scope -eq $scope } | Select-Object -First 1
        if ($entry -and [string]$entry.ExecutionPolicy -ne 'Undefined') { return [string]$entry.ExecutionPolicy }
    }
    'RemoteSigned'   # PowerShell 7's default on Windows
}

function Test-Internet {
    # HTTPS rather than ping: some networks and VPNs drop ICMP.
    try {
        $null = Invoke-WebRequest -Uri 'https://github.com' -Method Head -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
        $true
    }
    catch { $false }
}

###############################################################################
# Prompts
###############################################################################

# The one place that reads the keyboard, so tests can answer instead.
function Read-Answer {
    param([Parameter(Mandatory)][string]$Prompt)
    Read-Host -Prompt $Prompt
}

# Ask a yes/no question; Enter takes the default.
function Read-YesNo {
    param([Parameter(Mandatory)][string]$Question, [ValidateSet('Y', 'N')][string]$Default = 'Y')
    $hint = 'y/N'
    if ($Default -eq 'Y') { $hint = 'Y/n' }
    while ($true) {
        $reply = [string](Read-Answer -Prompt ('  [?] {0} [{1}]' -f $Question, $hint))
        if (-not $reply.Trim()) { $reply = $Default }
        if ($reply -match '^\s*[Yy]') { return $true }
        if ($reply -match '^\s*[Nn]') { return $false }
    }
}

# Rebuild the command line for "pwsh -File bootstrap.ps1 ...": switches by
# name only, arrays joined with commas (-File passes every value as text).
function ConvertTo-RelaunchArgument {
    param([Parameter(Mandatory)][System.Collections.IDictionary]$BoundParameters)
    foreach ($key in @($BoundParameters.Keys | Sort-Object)) {
        $value = $BoundParameters[$key]
        if ($value -is [System.Management.Automation.SwitchParameter]) {
            if ($value.IsPresent) { '-' + $key }
        }
        elseif ($value -is [array]) {
            '-' + $key
            ($value -join ',')
        }
        else {
            '-' + $key
            [string]$value
        }
    }
}

###############################################################################
# winget (swag/windows/winget and swag/windows/msstore)
###############################################################################

function Test-Winget {
    Test-CommandOnPath -Name 'winget'
}

# Run winget quietly and return its exit code. The one place that calls it.
function Invoke-Winget {
    param([Parameter(Mandatory)][string[]]$Argument)
    & winget @Argument *> $null
    $LASTEXITCODE
}

# Package ids from the JSON `winget export` writes.
function ConvertFrom-WingetExport {
    param([AllowEmptyString()][string]$Json)
    if (-not $Json -or -not $Json.Trim()) { return }
    $data = $Json | ConvertFrom-Json
    foreach ($source in @($data.Sources)) {
        foreach ($package in @($source.Packages)) {
            if ($package.PackageIdentifier) { [string]$package.PackageIdentifier }
        }
    }
}

# Ids of everything winget sees as installed from its own source, read once
# with `winget export` instead of one call per app. The temporary file goes.
function Get-WingetInstalledId {
    param([switch]$AcceptSourceAgreements)
    $ids = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    if (-not (Test-Winget)) { return , $ids }
    $file = Join-SpartaPath ([IO.Path]::GetTempPath()) ('sparta-winget-{0}.json' -f [guid]::NewGuid())
    try {
        $wingetArgs = @('export', '--output', $file, '--source', 'winget', '--disable-interactivity')
        if ($AcceptSourceAgreements) { $wingetArgs += '--accept-source-agreements' }
        $null = Invoke-Winget -Argument $wingetArgs
        if (Test-Path -LiteralPath $file) {
            foreach ($id in ConvertFrom-WingetExport -Json ([string](Get-Content -LiteralPath $file -Raw))) { [void]$ids.Add($id) }
        }
    }
    finally {
        Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
    }
    , $ids
}

# Names in Settings > Apps (the Uninstall registry keys), read once.
function Get-InstalledAppName {
    if (-not $script:OnWindows) { return }
    $keys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName } | ForEach-Object { [string]$_.DisplayName }
}

# True if Name is a whole word or phrase in one of Names: "Zoom" matches
# "Zoom Workplace", but "Loom" doesn't match "Bloomberg".
function Test-NameInList {
    param([Parameter(Mandatory)][string]$Name, [string[]]$Names)
    $pattern = '(?i)(^|[^\w])' + [regex]::Escape($Name) + '($|[^\w])'
    foreach ($n in $Names) {
        if ($n -match $pattern) { return $true }
    }
    $false
}

# An app counts as installed if winget knows its id, or an app with its
# ::Name is in Settings > Apps however it got there (like slay's look in
# /Applications).
function Test-WingetApp {
    param([Parameter(Mandatory)][string]$Entry, $InstalledId, [string[]]$AppName)
    $e = Split-SwagEntry -Entry $Entry
    if ($null -ne $InstalledId -and $InstalledId.Contains($e.Key)) { return $true }
    if ($e.Name -cne $e.Key -and (Test-NameInList -Name $e.Name -Names $AppName)) { return $true }
    $false
}

# Ask winget about one id. Used after a failed install, and for Store apps
# (winget export only covers winget's own source).
function Test-WingetListed {
    param([Parameter(Mandatory)][string]$Id, [string]$Source = 'winget', [switch]$AcceptSourceAgreements)
    $wingetArgs = @('list', '--exact', '--id', $Id, '--source', $Source, '--disable-interactivity')
    if ($AcceptSourceAgreements) { $wingetArgs += '--accept-source-agreements' }
    (Invoke-Winget -Argument $wingetArgs) -eq 0
}

function Install-WingetApp {
    param([Parameter(Mandatory)][string]$Entry, [string]$Source = 'winget', $InstalledId, [string[]]$AppName)
    $e = Split-SwagEntry -Entry $Entry
    $installed = Test-WingetApp -Entry $Entry -InstalledId $InstalledId -AppName $AppName
    if (-not $installed -and $Source -ne 'winget') {
        $installed = Test-WingetListed -Id $e.Key -Source $Source -AcceptSourceAgreements
    }
    if ($installed) {
        Write-Skip ('{0} already installed. Skipped.' -f $e.Name)
        return
    }
    Write-Installing ('Installing {0}' -f $e.Name)
    $wingetArgs = @('install', '--exact', '--id', $e.Key, '--source', $Source,
        '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
    $code = 1
    # Per-user first: no admin prompt when the app has a per-user installer.
    if ($Source -eq 'winget') { $code = Invoke-Winget -Argument ($wingetArgs + @('--scope', 'user')) }
    if ($code -ne 0) { $code = Invoke-Winget -Argument $wingetArgs }
    # winget has several "that's fine" exit codes (already there, reboot
    # needed...), so ask it again rather than trust the code.
    if ($code -eq 0 -or (Test-WingetListed -Id $e.Key -Source $Source -AcceptSourceAgreements)) {
        Write-Installed
    }
    else {
        Add-Failure ('winget {0} ({1}; if it asked for admin rights, approve the prompt or use an admin account)' -f $e.Key, $e.Name)
    }
}

###############################################################################
# scoop (swag/windows/buckets and swag/windows/scoop)
###############################################################################

function Test-Scoop {
    Test-CommandOnPath -Name 'scoop'
}

# Where scoop keeps apps: your own install, then the global one.
function Get-ScoopRoot {
    $userRoot = $env:SCOOP
    if (-not $userRoot) { $userRoot = Join-SpartaPath $HOME 'scoop' }
    $globalRoot = $env:SCOOP_GLOBAL
    if (-not $globalRoot -and $env:ProgramData) { $globalRoot = Join-SpartaPath $env:ProgramData 'scoop' }
    @($userRoot, $globalRoot) | Where-Object { $_ }
}

# Run scoop quietly. scoop is a PowerShell script, so it gets PowerShell's
# default error handling; success is checked afterwards by looking for the app.
function Invoke-Scoop {
    param([Parameter(Mandatory)][string[]]$Argument)
    $ErrorActionPreference = 'Continue'
    try { & scoop @Argument *> $null }
    catch { Write-Verbose ('scoop {0}: {1}' -f ($Argument -join ' '), $_) }
}

# Installed if its "current" folder exists, which is how scoop itself tells.
function Test-ScoopApp {
    param([Parameter(Mandatory)][string]$Name, [string[]]$Root = @(Get-ScoopRoot))
    foreach ($r in $Root) {
        if (Test-Path -LiteralPath (Join-SpartaPath $r 'apps' $Name 'current')) { return $true }
    }
    $false
}

function Test-ScoopBucket {
    param([Parameter(Mandatory)][string]$Name, [string[]]$Root = @(Get-ScoopRoot))
    foreach ($r in $Root) {
        if (Test-Path -LiteralPath (Join-SpartaPath $r 'buckets' $Name)) { return $true }
    }
    $false
}

# Install scoop, for you only (no admin). The official installer is saved to
# a temporary file and run from there, then removed.
function Install-Scoop {
    if (Test-Scoop) {
        Write-Skip 'scoop already installed. Skipped.'
        return $true
    }
    Write-Installing 'Installing scoop'
    $installer = Join-SpartaPath ([IO.Path]::GetTempPath()) 'install-scoop.ps1'
    try {
        Invoke-RestMethod -Uri 'https://get.scoop.sh' -OutFile $installer -ErrorAction Stop
        if (Test-Elevated) { & $installer -RunAsAdmin *> $null } else { & $installer *> $null }
    }
    catch { Write-Verbose ('scoop installer: {0}' -f $_) }
    finally { Remove-Item -LiteralPath $installer -Force -ErrorAction SilentlyContinue }
    Sync-SessionPath
    if (Test-Scoop) {
        Write-Installed
        return $true
    }
    Add-Failure 'scoop (see https://scoop.sh)'
    $false
}

# "name" or "name::git URL" from swag/windows/buckets.
function Install-ScoopBucket {
    param([Parameter(Mandatory)][string]$Entry)
    $e = Split-SwagEntry -Entry $Entry
    if (Test-ScoopBucket -Name $e.Key) {
        Write-Skip ('bucket {0} already added. Skipped.' -f $e.Key)
        return
    }
    Write-Installing ('Adding bucket {0}' -f $e.Key)
    $scoopArgs = @('bucket', 'add', $e.Key)
    if ($Entry -match '::') { $scoopArgs += $e.Name }
    Invoke-Scoop -Argument $scoopArgs
    if (Test-ScoopBucket -Name $e.Key) { Write-Installed } else { Add-Failure ('scoop bucket {0}' -f $e.Key) }
}

function Install-ScoopTool {
    param([Parameter(Mandatory)][string]$Entry)
    $s = Split-ScoopEntry -Entry $Entry
    if (Test-ScoopApp -Name $s.Name) {
        Write-Skip ('{0} already installed. Skipped.' -f $s.Name)
        return
    }
    if (Test-CommandOnPath -Name $s.Command) {
        Write-Skip ('{0} is already on PATH (installed another way). Skipped.' -f $s.Command)
        return
    }
    Write-Installing ('Installing {0}' -f $s.Name)
    Invoke-Scoop -Argument @('install', $s.Id)
    if (Test-ScoopApp -Name $s.Name) { Write-Installed } else { Add-Failure ('scoop {0}' -f $s.Id) }
}

###############################################################################
# Node (fnm), npm, uv and PowerShell modules
###############################################################################

# Put fnm's Node on PATH for this script, as the profile does in your shells.
function Import-FnmEnv {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingInvokeExpression', '', Justification = 'fnm env prints the PowerShell lines that set its environment variables; running them is how fnm is loaded.')]
    param()
    if (-not (Test-CommandOnPath -Name 'fnm')) { return $false }
    $code = (& fnm env --shell powershell) | Out-String
    if ($code.Trim()) { Invoke-Expression $code }
    $true
}

function Get-FnmList {
    & fnm list 2> $null
}

# The line of `fnm list` marked "default" ("* v20.18.0 default"), if any.
function Get-FnmDefault {
    param([string[]]$List = @(Get-FnmList))
    $List | Where-Object { $_ -match '\bdefault\b' } | Select-Object -First 1
}

# Install Node and make it fnm's default, unless there is a default already.
# Never changes a default you picked yourself (slay does the same with nvm).
function Install-Node {
    param([Parameter(Mandatory)][string]$Version)
    if (-not (Import-FnmEnv)) {
        Write-Warn 'fnm not found (it comes from swag/windows/scoop). Skipping Node.'
        return
    }
    $default = Get-FnmDefault
    if ($default) {
        Write-Skip ('fnm default is {0}. Skipped.' -f ($default -replace '^[\s*]+', '' -replace '\s+default.*$', ''))
        return
    }
    Write-Installing ('Installing Node {0} with fnm' -f $Version)
    & fnm install $Version *> $null
    & fnm default $Version *> $null
    & fnm use default *> $null
    if (Get-FnmDefault) { Write-Installed } else { Add-Failure ('node {0} (fnm)' -f $Version) }
}

# Names in `npm ls -g --json` output.
function ConvertFrom-NpmList {
    param([AllowEmptyString()][string]$Json)
    if (-not $Json -or -not $Json.Trim()) { return }
    try { $data = $Json | ConvertFrom-Json -ErrorAction Stop }
    catch { return }
    if ($data.dependencies) {
        $data.dependencies.PSObject.Properties | ForEach-Object { $_.Name }
    }
}

# Global npm packages, from one `npm ls -g` call. Without npm on PATH (no
# profile loaded, e.g. in -Check), fnm runs npm with its default Node.
function Get-NpmGlobalPackage {
    $json = ''
    if (Test-CommandOnPath -Name 'npm') {
        $json = (& npm ls -g --depth=0 --json 2> $null) | Out-String
    }
    elseif (Test-CommandOnPath -Name 'fnm') {
        $json = (& fnm exec --using=default npm ls -g --depth=0 --json 2> $null) | Out-String
    }
    ConvertFrom-NpmList -Json $json
}

# "package::command" from swag/npm, installed with npm (no admin: fnm keeps
# Node in your user folder).
function Install-NpmPackage {
    param([Parameter(Mandatory)][string]$Entry, [string[]]$Installed)
    $e = Split-SwagEntry -Entry $Entry
    if ($Installed -contains $e.Key -or (Test-CommandOnPath -Name $e.Name)) {
        Write-Skip ('{0} already installed. Skipped.' -f $e.Key)
        return
    }
    Write-Installing ('Installing {0}' -f $e.Key)
    & npm install -g $e.Key *> $null
    if ((Test-CommandOnPath -Name $e.Name) -or (@(Get-NpmGlobalPackage) -contains $e.Key)) { Write-Installed }
    else { Add-Failure ('npm {0}' -f $e.Key) }
}

# Tool names in `uv tool list` output ("datasette v0.65.1", then "- ..." lines).
function ConvertFrom-UvToolList {
    param([string[]]$Line)
    foreach ($l in $Line) {
        if ($l -match '^(\S+)\s+v\d') { $Matches[1] }
    }
}

function Get-UvTool {
    if (-not (Test-CommandOnPath -Name 'uv')) { return }
    ConvertFrom-UvToolList -Line @(& uv tool list 2> $null)
}

function Install-UvTool {
    param([Parameter(Mandatory)][string]$Name, [string[]]$Installed)
    if ($Installed -contains $Name) {
        Write-Skip ('{0} already installed. Skipped.' -f $Name)
        return
    }
    Write-Installing ('Installing {0}' -f $Name)
    & uv tool install $Name *> $null
    if (@(Get-UvTool) -contains $Name) { Write-Installed } else { Add-Failure ('uv tool {0}' -f $Name) }
}

function Test-PSModule {
    param([Parameter(Mandatory)][string]$Name)
    [bool](Get-Module -ListAvailable -Name $Name -ErrorAction SilentlyContinue)
}

# From the PowerShell Gallery, for you only (no admin).
function Install-PSModuleItem {
    param([Parameter(Mandatory)][string]$Name)
    if (Test-PSModule -Name $Name) {
        Write-Skip ('{0} already installed. Skipped.' -f $Name)
        return
    }
    Write-Installing ('Installing {0}' -f $Name)
    try {
        if (Get-Command -Name Install-PSResource -ErrorAction SilentlyContinue) {
            Install-PSResource -Name $Name -Scope CurrentUser -TrustRepository -ErrorAction Stop
        }
        else {
            Install-Module -Name $Name -Scope CurrentUser -Force -ErrorAction Stop
        }
    }
    catch { Write-Verbose ('{0}: {1}' -f $Name, $_) }
    if (Test-PSModule -Name $Name) { Write-Installed } else { Add-Failure ('PowerShell module {0}' -f $Name) }
}

###############################################################################
# Shell, git and tool configs
###############################################################################

# bootstrap.ps1 links ~/.config/sparta to this repo's swag folder (a junction,
# which needs no admin). The profile, git and tool configs point at that
# stable path, so moving the repo only needs a re-run.
function Get-SpartaHome {
    Join-SpartaPath $HOME '.config' 'sparta'
}

# Where Windows won't let bootstrap.ps1 make a symlink it copies the file, and
# remembers the copy's hash here, so -Check can tell a stale copy from yours.
function Get-CopyRecordPath {
    Join-SpartaPath $HOME '.config' 'sparta-copies.json'
}

# The block bootstrap.ps1 adds to your PowerShell 7 profile. Single quotes:
# $HOME is read when the profile runs.
$script:ProfileBlockBody = 'if (Test-Path "$HOME/.config/sparta/dotfiles/profile.ps1") { . "$HOME/.config/sparta/dotfiles/profile.ps1" }'

# git reads "~" in include.path itself, so these stay literal.
$script:GitIncludes = @('~/.config/sparta/dotfiles/gitconfig', '~/.config/sparta/dotfiles/gitconfig.windows')

# The folder espanso reads, in espanso's own order: ~/.espanso, then
# ~/.config/espanso, then %APPDATA%\espanso, whichever exists first. With
# none yet, ~/.config/espanso, so the tree matches the Mac's.
function Get-EspansoDir {
    param([string]$HomeDir = $HOME, [string]$AppData = $env:APPDATA)
    $candidates = @((Join-SpartaPath $HomeDir '.espanso'), (Join-SpartaPath $HomeDir '.config' 'espanso'))
    if ($AppData) { $candidates += Join-SpartaPath $AppData 'espanso' }
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c -PathType Container) { return $c }
    }
    Join-SpartaPath $HomeDir '.config' 'espanso'
}

# Windows Terminal reads extra profiles ("fragments") from here.
function Get-TerminalFragmentDir {
    if (-not $env:LOCALAPPDATA) { return $null }
    Join-SpartaPath $env:LOCALAPPDATA 'Microsoft' 'Windows Terminal' 'Fragments' 'sparta'
}

# Files bootstrap.ps1 links into place: Source (through ~/.config/sparta,
# like slay's links) and Destination.
function Get-SpartaLink {
    param(
        [string]$SpartaHome = (Get-SpartaHome),
        [string]$HomeDir = $HOME,
        [string]$EspansoDir = (Get-EspansoDir),
        [string]$TerminalDir = (Get-TerminalFragmentDir)
    )
    $links = @(
        @{ From = 'dotfiles/gitignore'; To = (Join-SpartaPath $HomeDir '.config' 'git' 'ignore') },
        @{ From = 'config/starship.toml'; To = (Join-SpartaPath $HomeDir '.config' 'starship.toml') },
        @{ From = 'config/atuin/config.toml'; To = (Join-SpartaPath $HomeDir '.config' 'atuin' 'config.toml') },
        @{ From = 'config/espanso/config/default.yml'; To = (Join-SpartaPath $EspansoDir 'config' 'default.yml') },
        @{ From = 'config/espanso/match/base.yml'; To = (Join-SpartaPath $EspansoDir 'match' 'base.yml') }
    )
    if ($TerminalDir) {
        $links += @{ From = 'config/windows-terminal/sparta.json'; To = (Join-SpartaPath $TerminalDir 'sparta.json') }
    }
    foreach ($link in $links) {
        [pscustomobject]@{
            Source      = Join-SpartaPath -Part (@($SpartaHome) + ($link.From -split '/'))
            Destination = $link.To
        }
    }
}

function Test-SamePath {
    param([string]$Path, [string]$Other)
    if (-not $Path -or -not $Other) { return $false }
    $a = [IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
    $b = [IO.Path]::GetFullPath($Other).TrimEnd('\', '/')
    if ($script:OnWindows) { return $a -ieq $b }
    $a -ceq $b
}

# Where a symlink or junction points, or $null if Path isn't a link.
function Get-LinkTarget {
    param([Parameter(Mandatory)][string]$Path)
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if ($null -eq $item -or -not $item.LinkType) { return $null }
    [string](@($item.Target)[0])
}

function Read-CopyRecord {
    param([string]$Path = (Get-CopyRecordPath))
    $record = @{}
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        try {
            $data = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -ErrorAction Stop
            foreach ($p in $data.PSObject.Properties) { $record[$p.Name] = [string]$p.Value }
        }
        catch { Write-Verbose ('Ignoring {0}: {1}' -f $Path, $_) }
    }
    $record
}

function Save-CopyRecord {
    param([Parameter(Mandatory)][hashtable]$Record, [string]$Path = (Get-CopyRecordPath))
    if ($Record.Count -eq 0 -and -not (Test-Path -LiteralPath $Path)) { return }
    $folder = Split-Path -Parent $Path
    if ($folder -and -not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    ($Record | ConvertTo-Json) | Set-Content -LiteralPath $Path -Encoding UTF8
}

# How a file bootstrap.ps1 manages looks right now:
#   Missing    nothing there
#   Linked     a link to sparta's file
#   Copy       sparta's copy, up to date (Windows without symlink rights)
#   StaleCopy  sparta's copy, untouched, but sparta's file changed since
#   Foreign    someone else's file, or a sparta copy you edited: yours
function Get-LinkState {
    param([Parameter(Mandatory)][string]$Source, [Parameter(Mandatory)][string]$Destination, [hashtable]$CopyRecord = @{})
    $item = Get-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue
    if ($null -eq $item) { return 'Missing' }
    if ($item.LinkType -eq 'SymbolicLink' -or $item.LinkType -eq 'Junction') {
        if (Test-SamePath -Path (Get-LinkTarget -Path $Destination) -Other $Source) { return 'Linked' }
        return 'Foreign'
    }
    if ($item.PSIsContainer) { return 'Foreign' }
    $recorded = $CopyRecord[$Destination]
    if (-not $recorded) { return 'Foreign' }
    if ((Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash -ne $recorded) { return 'Foreign' }
    if ((Test-Path -LiteralPath $Source -PathType Leaf) -and (Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash -ne $recorded) {
        return 'StaleCopy'
    }
    'Copy'
}

# One answer to "[s]kip, [S]kip all, [o]verwrite, [O]verwrite all, [b]ackup,
# [B]ackup all?" -> skip, overwrite or backup ($null if it isn't one of them).
# Capitals also answer every later conflict. Case matters, as in slay.
function Resolve-ConflictChoice {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Choice, [Parameter(Mandatory)][hashtable]$State)
    switch -CaseSensitive ($Choice.Trim()) {
        's' { return 'skip' }
        'S' { $State.All = 'skip'; return 'skip' }
        'o' { return 'overwrite' }
        'O' { $State.All = 'overwrite'; return 'overwrite' }
        'b' { return 'backup' }
        'B' { $State.All = 'backup'; return 'backup' }
    }
    $null
}

# What to do with a file in the way: an earlier "all" answer (or -OnConflict),
# else ask until the answer is one of the six.
function Get-ConflictAction {
    param([Parameter(Mandatory)][string]$Destination, [Parameter(Mandatory)][string]$SourceName, [Parameter(Mandatory)][hashtable]$State)
    if ($State.All) { return $State.All }
    while ($true) {
        $prompt = "  [!] File already exists: {0} ({1}), what do you want to do?`n     [s]kip, [S]kip all, [o]verwrite, [O]verwrite all, [b]ackup, [B]ackup all?" -f $Destination, $SourceName
        $action = Resolve-ConflictChoice -Choice ([string](Read-Answer -Prompt $prompt)) -State $State
        if ($action) { return $action }
    }
}

# "<file>.backup", or with a timestamp if that is taken, so an earlier backup
# is never overwritten.
function Get-BackupPath {
    param([Parameter(Mandatory)][string]$Path, [datetime]$Now = (Get-Date))
    $backup = '{0}.backup' -f $Path
    if (Test-Path -LiteralPath $backup) { $backup = '{0}.backup-{1}' -f $Path, $Now.ToString('yyyyMMdd-HHmmss') }
    $backup
}

# Link Destination to Source, like slay's _link_file. Where Windows doesn't
# allow symlinks (no Developer Mode, not admin) the file is copied instead and
# its hash recorded. Anything that isn't sparta's gets the prompt first.
# -Directory makes a junction (no admin needed). Returns $true if it changed
# something.
function Install-SpartaLink {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination,
        [Parameter(Mandatory)][hashtable]$Conflict,
        [Parameter(Mandatory)][hashtable]$CopyRecord,
        [switch]$Directory
    )
    $pretty = Format-HomePath -Path $Destination
    $state = Get-LinkState -Source $Source -Destination $Destination -CopyRecord $CopyRecord
    if ($state -eq 'Linked') {
        Write-Skip ('{0} already linked. Skipped.' -f $pretty)
        return $false
    }
    if ($state -eq 'Copy') {
        Write-Skip ('{0} is an up-to-date copy. Skipped.' -f $pretty)
        return $false
    }
    if ($state -eq 'Foreign') {
        $action = Get-ConflictAction -Destination $pretty -SourceName (Split-Path -Leaf $Source) -State $Conflict
        if ($action -eq 'skip') {
            Write-Skip ('{0} is yours. Kept.' -f $pretty)
            return $false
        }
        if ($action -eq 'backup') {
            $backup = Get-BackupPath -Path $Destination
            Move-Item -LiteralPath $Destination -Destination $backup -Force
            Write-Ok ('moved {0} to {1}' -f $pretty, (Format-HomePath -Path $backup))
        }
    }
    if ($state -ne 'Missing' -and (Test-Path -LiteralPath $Destination)) {
        # Overwrite, or refresh an untouched stale copy. A link is removed
        # as a link: what it points at stays.
        $item = Get-Item -LiteralPath $Destination -Force
        if ($item.LinkType -or -not $item.PSIsContainer) { $item.Delete() }
        else { Remove-Item -LiteralPath $Destination -Recurse -Force }
        if ($state -eq 'Foreign') { Write-Ok ('deleted {0}' -f $pretty) }
    }
    $parent = Split-Path -Parent $Destination
    if ($parent -and -not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }

    if ($Directory) {
        $type = 'SymbolicLink'
        if ($script:OnWindows) { $type = 'Junction' }
        New-Item -ItemType $type -Path $Destination -Target $Source -ErrorAction Stop | Out-Null
        Write-Ok ('linked {0} to {1}' -f $pretty, $Source)
        return $true
    }
    try {
        New-Item -ItemType SymbolicLink -Path $Destination -Target $Source -ErrorAction Stop | Out-Null
        $CopyRecord.Remove($Destination)
        Write-Ok ('linked {0}' -f $pretty)
    }
    catch {
        Copy-Item -LiteralPath $Source -Destination $Destination -Force
        $CopyRecord[$Destination] = (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash
        Write-Ok ('copied to {0} (turn on Developer Mode to get links instead)' -f $pretty)
    }
    $true
}

function Test-SpartaBlock {
    param([Parameter(Mandatory)][string]$Path)
    (Test-Path -LiteralPath $Path -PathType Leaf) -and [bool](Select-String -LiteralPath $Path -SimpleMatch -Pattern '# >>> sparta >>>' -Quiet)
}

# Append a block between "# >>> sparta >>>" markers, once. Re-runs see the
# marker and skip; deleting the block undoes it.
function Add-SpartaBlock {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Body)
    $pretty = Format-HomePath -Path $Path
    if (Test-SpartaBlock -Path $Path) {
        Write-Skip ('{0} already loads sparta. Skipped.' -f $pretty)
        return
    }
    $folder = Split-Path -Parent $Path
    if ($folder -and -not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $nl = [Environment]::NewLine
    $block = $nl + '# >>> sparta >>> (added by bootstrap.ps1; delete this block to undo)' + $nl + $Body + $nl + '# <<< sparta <<<' + $nl
    [IO.File]::AppendAllText($Path, $block)
    Write-Ok ('{0} now loads sparta' -f $pretty)
}

# include.path values as written ("~/.config/...") or as some shells expand
# them ("C:\Users\you/.config/..."), in one comparable form.
function ConvertTo-GitIncludeKey {
    param([Parameter(Mandatory)][string]$Path)
    $p = $Path.Trim()
    if ($HOME -and $p.StartsWith($HOME, [StringComparison]::OrdinalIgnoreCase)) { $p = '~' + $p.Substring($HOME.Length) }
    $p = $p.Replace('\', '/')
    if ($script:OnWindows) { $p = $p.ToLowerInvariant() }
    $p
}

function Test-GitInclude {
    param([Parameter(Mandatory)][string]$Wanted, [string[]]$Include)
    $key = ConvertTo-GitIncludeKey -Path $Wanted
    foreach ($i in $Include) {
        if ($i -and (ConvertTo-GitIncludeKey -Path $i) -ceq $key) { return $true }
    }
    $false
}

# git config, through small functions the tests can stand in for. Values go
# in "quotes": unquoted, PowerShell on Mac and Linux would expand a ~ itself.
function Get-GitInclude {
    & git config --global --get-all include.path 2> $null
}

function Add-GitInclude {
    param([Parameter(Mandatory)][string]$Path)
    & git config --global --add include.path "$Path"
}

function Read-GitSetting {
    param([Parameter(Mandatory)][string]$Key)
    [string](& git config --global $Key 2> $null)
}

function Write-GitSetting {
    param([Parameter(Mandatory)][string]$Key, [Parameter(Mandatory)][string]$Value)
    & git config --global $Key "$Value"
}

# Point ~/.gitconfig at sparta's git settings (plus the Windows ones) and ask
# for a commit name and email if none are set. Your ~/.gitconfig stays yours.
function Install-GitConfig {
    if (-not (Test-CommandOnPath -Name 'git')) {
        Write-Warn 'git not found. Skipping git settings.'
        return
    }
    $includes = @(Get-GitInclude)
    $main = $script:GitIncludes[0]
    $windows = $script:GitIncludes[1]
    if (Test-GitInclude -Wanted $main -Include $includes) {
        Write-Skip "git already includes sparta's settings. Skipped."
    }
    elseif (Test-CommandOnPath -Name 'delta') {
        Add-GitInclude -Path $main
        Write-Ok "git now includes sparta's settings (delta, difftastic, aliases)"
    }
    else {
        # sparta's gitconfig pages through delta; without it git shows nothing.
        Write-Warn "delta isn't installed yet, so git settings were skipped. Re-run bootstrap.ps1."
    }
    if (Test-GitInclude -Wanted $windows -Include $includes) {
        Write-Skip "git already includes sparta's Windows settings. Skipped."
    }
    else {
        Add-GitInclude -Path $windows
        Write-Ok "git now includes sparta's Windows settings (no CRLF conversion, long paths)"
    }
    foreach ($key in 'user.name', 'user.email') {
        if (Read-GitSetting -Key $key) {
            Write-Skip ('git {0} is set. Skipped.' -f $key)
            continue
        }
        $answer = [string](Read-Answer -Prompt ('  [?] git {0} for your commits (empty to skip)' -f $key))
        if ($answer.Trim()) { Write-GitSetting -Key $key -Value $answer.Trim() }
    }
}

# API keys live in ~\.secrets: made once from the template, readable only by
# you, never overwritten and never part of this repo.
function Install-SecretsFile {
    param([Parameter(Mandatory)][string]$Template, [string]$Path = (Join-SpartaPath $HOME '.secrets'))
    if (Test-Path -LiteralPath $Path) {
        Write-Skip '~\.secrets exists. Skipped.'
        return
    }
    Copy-Item -LiteralPath $Template -Destination $Path
    Protect-PrivateFile -Path $Path
    Write-Ok '~\.secrets created (only you can read it; add your keys there)'
}

# Only you can read or change the file: the Windows version of `install -m
# 600`. Drops inherited access and gives your account (by SID) full control.
function Protect-PrivateFile {
    param([Parameter(Mandatory)][string]$Path)
    if ($script:OnWindows) {
        $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        & icacls.exe $Path /inheritance:r /grant:r ('*{0}:(F)' -f $sid) *> $null
        if ($LASTEXITCODE -ne 0) { throw ('icacls could not make {0} private' -f $Path) }
    }
    else {
        & chmod 600 $Path
    }
}

function Test-PrivateFile {
    param([Parameter(Mandatory)][string]$Path)
    if (-not $script:OnWindows) { return ((Get-Item -LiteralPath $Path -Force).UnixMode -eq '-rw-------') }
    $acl = Get-Acl -LiteralPath $Path
    if (-not $acl.AreAccessRulesProtected) { return $false }
    $me = [Security.Principal.WindowsIdentity]::GetCurrent().User
    foreach ($rule in $acl.Access) {
        $sid = $rule.IdentityReference.Translate([Security.Principal.SecurityIdentifier])
        if ([string]$rule.AccessControlType -eq 'Allow' -and $sid -ne $me) { return $false }
    }
    $true
}

###############################################################################
# Windows settings
###############################################################################

# Settings bootstrap.ps1 offers to turn on. Each is asked once, and skipped
# when it is on already.
function Get-WindowsSetting {
    @(
        [pscustomobject]@{ Name = 'clipboard history (Win+V, in place of Maccy)'; Key = 'HKCU:\Software\Microsoft\Clipboard'; Value = 'EnableClipboardHistory'; Admin = $false },
        [pscustomobject]@{ Name = 'Developer Mode (lets sparta make links instead of copies)'; Key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'; Value = 'AllowDevelopmentWithoutDevLicense'; Admin = $true },
        [pscustomobject]@{ Name = 'long paths (deep node_modules folders stop failing)'; Key = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Value = 'LongPathsEnabled'; Admin = $true }
    )
}

function Test-RegistryFlag {
    param([Parameter(Mandatory)][string]$Key, [Parameter(Mandatory)][string]$Value)
    if (-not $script:OnWindows) { return $false }
    $item = Get-ItemProperty -LiteralPath $Key -Name $Value -ErrorAction SilentlyContinue
    ($null -ne $item) -and ($item.$Value -eq 1)
}

# Set a DWORD to 1. Under HKLM that needs admin: only this one reg.exe
# command is elevated, and Windows asks first.
function Enable-RegistryFlag {
    param([Parameter(Mandatory)][string]$Key, [Parameter(Mandatory)][string]$Value, [switch]$Admin)
    if (-not $Admin -or (Test-Elevated)) {
        # Only create a missing key: New-Item -Force on an existing key empties it.
        if (-not (Test-Path -LiteralPath $Key)) { New-Item -Path $Key -Force | Out-Null }
        Set-ItemProperty -LiteralPath $Key -Name $Value -Value 1 -Type DWord
        return
    }
    $regKey = $Key -replace '^HKLM:\\', 'HKLM\'
    $reg = Start-Process -FilePath 'reg.exe' -ArgumentList ('add "{0}" /v {1} /t REG_DWORD /d 1 /f' -f $regKey, $Value) -Verb RunAs -Wait -PassThru -WindowStyle Hidden
    if ($reg.ExitCode -ne 0) { throw ('reg.exe exited with {0}' -f $reg.ExitCode) }
}

function Install-WindowsSetting {
    foreach ($s in Get-WindowsSetting) {
        if (Test-RegistryFlag -Key $s.Key -Value $s.Value) {
            Write-Skip ('{0} is on. Skipped.' -f $s.Name)
            continue
        }
        $question = 'Turn on {0}?' -f $s.Name
        if ($s.Admin) { $question += ' Windows asks for admin rights.' }
        if (-not (Read-YesNo -Question $question -Default 'Y')) {
            Write-Skip ('{0} left off.' -f $s.Name)
            continue
        }
        try {
            Enable-RegistryFlag -Key $s.Key -Value $s.Value -Admin:$s.Admin
            Write-Ok ('{0} is on' -f $s.Name)
        }
        catch {
            $hint = ''
            if ($s.Admin) { $hint = ' It needs admin rights: the prompt was declined, or this account cannot approve it.' }
            Write-Warn ('{0} skipped: {1}.{2}' -f $s.Name, $_.Exception.Message.TrimEnd('.'), $hint)
        }
    }
}

###############################################################################
# Verify (read-only): .\bootstrap.ps1 -Check
###############################################################################
# Each Test-*List prints what is missing and returns $true if nothing is.
# They only read: no installs, no prompts, no agreements accepted.

function Test-WingetList {
    param([Parameter(Mandatory)][string]$SwagDir, [string[]]$AppName)
    Write-Step 'winget apps (swag/windows/winget)...'
    if (-not (Test-Winget)) {
        Write-Warn 'winget not found: install "App Installer" from the Microsoft Store'
        return $false
    }
    $ids = Get-WingetInstalledId
    $missing = 0
    foreach ($entry in Get-SwagList -Path (Join-SpartaPath $SwagDir 'windows' 'winget')) {
        if (-not (Test-WingetApp -Entry $entry -InstalledId $ids -AppName $AppName)) {
            Write-Warn ('missing: {0}' -f (Split-SwagEntry -Entry $entry).Key)
            $missing++
        }
    }
    if ($missing -eq 0) { Write-Ok 'Every app in swag/windows/winget is installed' }
    $missing -eq 0
}

function Test-StoreList {
    param([Parameter(Mandatory)][string]$SwagDir, [string[]]$AppName)
    Write-Step 'Microsoft Store apps (swag/windows/msstore)...'
    if (-not (Test-Winget)) {
        Write-Muted "[-] winget isn't installed, so Store apps weren't checked."
        return $false
    }
    $missing = 0
    foreach ($entry in Get-SwagList -Path (Join-SpartaPath $SwagDir 'windows' 'msstore')) {
        $e = Split-SwagEntry -Entry $entry
        if (-not (Test-WingetApp -Entry $entry -AppName $AppName) -and -not (Test-WingetListed -Id $e.Key -Source 'msstore')) {
            Write-Warn ('missing: {0}' -f $e.Name)
            $missing++
        }
    }
    if ($missing -eq 0) { Write-Ok 'Every app in swag/windows/msstore is installed' }
    $missing -eq 0
}

function Test-ScoopList {
    param([Parameter(Mandatory)][string]$SwagDir)
    Write-Step 'scoop tools (swag/windows/scoop)...'
    if (-not (Test-Scoop)) {
        Write-Warn 'scoop not found, so nothing in swag/windows/scoop is installed'
        return $false
    }
    $missing = 0
    foreach ($entry in Get-SwagList -Path (Join-SpartaPath $SwagDir 'windows' 'scoop')) {
        $s = Split-ScoopEntry -Entry $entry
        if (-not (Test-ScoopApp -Name $s.Name) -and -not (Test-CommandOnPath -Name $s.Command)) {
            Write-Warn ('missing: {0}' -f $s.Id)
            $missing++
        }
    }
    if ($missing -eq 0) { Write-Ok 'Every tool in swag/windows/scoop is installed' }
    $missing -eq 0
}

function Test-NpmList {
    param([Parameter(Mandatory)][string]$SwagDir)
    Write-Step 'Global npm packages (swag/npm)...'
    if (-not (Test-CommandOnPath -Name 'npm') -and -not (Test-CommandOnPath -Name 'fnm')) {
        Write-Warn 'npm not found: fnm has no Node yet'
        return $false
    }
    $installed = @(Get-NpmGlobalPackage)
    $missing = 0
    foreach ($entry in Get-SwagList -Path (Join-SpartaPath $SwagDir 'npm')) {
        $e = Split-SwagEntry -Entry $entry
        if ($installed -notcontains $e.Key -and -not (Test-CommandOnPath -Name $e.Name)) {
            Write-Warn ('missing: {0}' -f $e.Key)
            $missing++
        }
    }
    if ($missing -eq 0) { Write-Ok 'Every package in swag/npm is installed' }
    $missing -eq 0
}

function Test-UvList {
    param([Parameter(Mandatory)][string]$SwagDir)
    Write-Step 'Python tools (swag/pipx and swag/windows/uv)...'
    if (-not (Test-CommandOnPath -Name 'uv')) {
        Write-Warn 'uv not found (it comes from swag/windows/scoop)'
        return $false
    }
    $installed = @(Get-UvTool)
    $missing = 0
    $names = @(Get-SwagList -Path (Join-SpartaPath $SwagDir 'pipx')) + @(Get-SwagList -Path (Join-SpartaPath $SwagDir 'windows' 'uv'))
    foreach ($name in $names) {
        if ($installed -notcontains $name) {
            Write-Warn ('missing: {0}' -f $name)
            $missing++
        }
    }
    if ($missing -eq 0) { Write-Ok 'Every tool in swag/pipx and swag/windows/uv is installed' }
    $missing -eq 0
}

function Test-ModuleList {
    param([Parameter(Mandatory)][string]$SwagDir)
    Write-Step 'PowerShell modules (swag/windows/psmodules)...'
    $missing = 0
    foreach ($name in Get-SwagList -Path (Join-SpartaPath $SwagDir 'windows' 'psmodules')) {
        if (-not (Test-PSModule -Name $name)) {
            Write-Warn ('missing: {0}' -f $name)
            $missing++
        }
    }
    if ($missing -eq 0) { Write-Ok 'Every module in swag/windows/psmodules is installed' }
    $missing -eq 0
}

# One file bootstrap.ps1 links. Fine if linked, an up-to-date copy, or your
# own file (you chose to keep it). Missing, or a stale copy, counts.
function Test-ManagedFile {
    param([Parameter(Mandatory)][string]$Source, [Parameter(Mandatory)][string]$Destination, [hashtable]$CopyRecord = @{})
    $pretty = Format-HomePath -Path $Destination
    switch (Get-LinkState -Source $Source -Destination $Destination -CopyRecord $CopyRecord) {
        'Linked' { Write-Ok $pretty; return $true }
        'Copy' { Write-Ok ('{0} (a copy, up to date)' -f $pretty); return $true }
        'StaleCopy' { Write-Warn ('{0} is an old copy: re-run bootstrap.ps1 to refresh it' -f $pretty); return $false }
        'Foreign' { Write-Muted ("[-] {0} is your own file, not sparta's. Kept." -f $pretty); return $true }
    }
    Write-Warn ('missing: {0}' -f $pretty)
    $false
}

function Test-ConfigList {
    param([Parameter(Mandatory)][string]$SwagDir)
    Write-Step 'Shell, git and tool configs...'
    $ok = $true
    $record = Read-CopyRecord
    $ok = (Test-ManagedFile -Source $SwagDir -Destination (Get-SpartaHome)) -and $ok

    $profilePath = $PROFILE.CurrentUserAllHosts
    if ($profilePath -and (Test-SpartaBlock -Path $profilePath)) {
        Write-Ok ('{0} loads sparta' -f (Format-HomePath -Path $profilePath))
    }
    else {
        Write-Warn ("{0} doesn't load sparta yet" -f (Format-HomePath -Path ([string]$profilePath)))
        $ok = $false
    }

    if (Test-CommandOnPath -Name 'git') {
        $includes = @(Get-GitInclude)
        foreach ($include in $script:GitIncludes) {
            if (Test-GitInclude -Wanted $include -Include $includes) { Write-Ok ('git includes {0}' -f $include) }
            else {
                Write-Warn ("git doesn't include {0} yet" -f $include)
                $ok = $false
            }
        }
    }
    else {
        Write-Warn 'git not found'
        $ok = $false
    }

    $secrets = Join-SpartaPath $HOME '.secrets'
    if (-not (Test-Path -LiteralPath $secrets -PathType Leaf)) {
        Write-Warn ('missing: {0}' -f (Format-HomePath -Path $secrets))
        $ok = $false
    }
    elseif (Test-PrivateFile -Path $secrets) {
        Write-Ok ('{0} (only you can read it)' -f (Format-HomePath -Path $secrets))
    }
    else {
        Write-Warn ('{0} is readable by other accounts. bootstrap.ps1 never changes an existing one; see the README.' -f (Format-HomePath -Path $secrets))
    }

    foreach ($link in Get-SpartaLink) {
        $ok = (Test-ManagedFile -Source $link.Source -Destination $link.Destination -CopyRecord $record) -and $ok
    }
    $ok
}

function Test-ScriptSyntax {
    param([Parameter(Mandatory)][string]$Path)
    $errors = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$errors)
    foreach ($e in $errors) {
        Write-Fail ('{0}, line {1}: {2}' -f (Split-Path -Leaf $Path), $e.Extent.StartLineNumber, $e.Message)
    }
    @($errors).Count -eq 0
}

# Shown, not counted: bootstrap.ps1 asks before it changes them.
function Show-WindowsSettingState {
    Write-Step 'Windows settings (shown, not counted: bootstrap.ps1 asks first)...'
    if (-not $script:OnWindows) {
        Write-Muted '[-] Not Windows: skipped.'
        return
    }
    foreach ($s in Get-WindowsSetting) {
        if (Test-RegistryFlag -Key $s.Key -Value $s.Value) { Write-Ok ('{0} is on' -f $s.Name) }
        else { Write-Muted ('[-] {0} is off' -f $s.Name) }
    }
}

# Everything bootstrap.ps1 sets up, without changing anything. Prints what is
# missing and returns $true only if nothing is.
function Invoke-SpartaCheck {
    param([Parameter(Mandatory)][string]$SwagDir)
    $names = @(Get-InstalledAppName)
    $results = @(
        (Test-WingetList -SwagDir $SwagDir -AppName $names),
        (Test-StoreList -SwagDir $SwagDir -AppName $names),
        (Test-ScoopList -SwagDir $SwagDir),
        (Test-NpmList -SwagDir $SwagDir),
        (Test-UvList -SwagDir $SwagDir),
        (Test-ModuleList -SwagDir $SwagDir),
        (Test-ConfigList -SwagDir $SwagDir)
    )
    Write-Step 'PowerShell profile syntax...'
    $syntax = Test-ScriptSyntax -Path (Join-SpartaPath $SwagDir 'dotfiles' 'profile.ps1')
    if ($syntax) { Write-Ok 'profile.ps1 parses cleanly' }
    Show-WindowsSettingState
    $syntax -and -not ($results -contains $false)
}

###############################################################################
# Text Formatting
###############################################################################

# Lines inside a rounded box, like slay's banner.
function Write-Box {
    param([Parameter(Mandatory)][AllowEmptyString()][string[]]$Line)
    $width = ($Line | Measure-Object -Property Length -Maximum).Maximum + 2
    $bar = $script:Glyph.Line * $width
    $side = [string][char]0x2502
    Write-Host ('  {0}{1}{2}' -f [char]0x256D, $bar, [char]0x256E)
    foreach ($l in $Line) { Write-Host ('  {0} {1} {0}' -f $side, $l.PadRight($width - 2)) }
    Write-Host ('  {0}{1}{2}' -f [char]0x2570, $bar, [char]0x256F)
}

function Write-Lemonated {
    Write-Host ''
    Write-Host ("  Congrats! You're in formation! {0}" -f $script:Glyph.Lemon)
    Write-Host ''
    Write-Box -Line @(
        'Thanks for using Sparta!',
        'If you liked it, then you should put a star on it!',
        '',
        'https://github.com/kunalganglani'
    )
    Write-Host ''
}
