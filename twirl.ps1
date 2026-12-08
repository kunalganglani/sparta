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
        (Test-ModuleList -SwagDir $SwagDir)
    )
    -not ($results -contains $false)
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
