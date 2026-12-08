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
