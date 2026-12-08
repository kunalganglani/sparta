<#
.SYNOPSIS
Set up or update a Windows PC for design and development: the Windows twin of
./slay. Safe to run more than once.

.DESCRIPTION
Installs the CLI tools in swag/windows/scoop, the apps in swag/windows/winget
and swag/windows/msstore, Node with fnm and the shared swag/npm packages, the
Python tools in swag/pipx and swag/windows/uv, and the PowerShell modules in
swag/windows/psmodules. Then it offers three Windows settings, and wires up
the PowerShell profile, git and the tool configs (asking before it replaces
a file that isn't sparta's). It skips what is already done, carries on when
something fails and lists the failures at the end.

Started from Windows PowerShell 5.1, it installs PowerShell 7 with winget and
runs itself again there with the same options.

.PARAMETER Check
Only report what is missing. Installs nothing, changes nothing, asks nothing.

.PARAMETER NodeVersion
The Node version fnm installs and makes the default when there is no default
yet. Default: $env:NODE_VERSION, else 20.

.PARAMETER OnConflict
What to do when a config file sparta links is already there and isn't
sparta's: Ask (default), Skip, Backup or Overwrite.

.PARAMETER Only
Run only these stages, e.g. -Only scoop,configs. Stages: scoop, winget,
msstore, node, npm, python, modules, settings, configs, hotsauce.

.PARAMETER SwagDir
Use another swag folder (for tests). Default: the swag folder next to this
script.

.PARAMETER AllowElevated
Run from an administrator window anyway (CI runners are admin). Normally the
script refuses: scoop and some installers don't work from an admin shell.

.EXAMPLE
.\bootstrap.ps1 -Check

.EXAMPLE
.\bootstrap.ps1
#>
[CmdletBinding()]
param(
    [switch]$Check,
    [switch]$Help,
    [string]$NodeVersion,
    [ValidateSet('Ask', 'Skip', 'Backup', 'Overwrite')]
    [string]$OnConflict = 'Ask',
    [string[]]$Only,
    [string]$SwagDir,
    [switch]$AllowElevated
)

# Keep this file ASCII-only: Windows PowerShell 5.1 has to parse it.

###############################################################################
# TWIRL: helper functions
###############################################################################

$twirl = Join-Path $PSScriptRoot 'twirl.ps1'
if (-not (Test-Path -LiteralPath $twirl)) {
    Write-Host ''
    Write-Host ' [!] twirl.ps1 not found. First, you need to twirl on your haters.'
    exit 1
}
. $twirl

$Stages = @('scoop', 'winget', 'msstore', 'node', 'npm', 'python', 'modules', 'settings', 'configs', 'hotsauce')

function Show-Usage {
    Write-Host 'Usage: .\bootstrap.ps1          set up or update this PC (safe to re-run)'
    Write-Host '       .\bootstrap.ps1 -Check   only report what is missing; changes nothing'
    Write-Host ''
    Write-Host 'Options: -NodeVersion 22   -OnConflict Ask|Skip|Backup|Overwrite'
    Write-Host ('         -Only {0}' -f ($Stages -join ','))
    Write-Host '         -SwagDir <folder>   -AllowElevated'
    Write-Host 'More: Get-Help .\bootstrap.ps1 -Detailed'
}

function Show-Banner {
    $art = @'

   _
  | |
  | |  __   ,_    _  _  _    __, _|_ {0}  __   _  _
  |/  /  \_/  |  / |/ |/ |  /  |  |  |  /  \_/ |/ |
  |__/\__/    |_/  |  |  |_/\_/|_/|_/|_/\__/   |  |
  |\  ---------------------------------------------
  |/  Cause you slay               [for PowerShell 7]
'@
    Write-Host ($art -f $script:Glyph.Lemon)
    Write-Box -Line @(
        "Okay developers now let's get in formation.",
        'Safe to run multiple times on the same machine.',
        'It installs or skips packages based on what is',
        'already installed on the machine.'
    )
    $os = [System.Runtime.InteropServices.RuntimeInformation]::OSDescription
    $arch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture
    Write-Host ('   {0} // {1} // PowerShell {2}' -f $os, $arch, $PSVersionTable.PSVersion) -ForegroundColor DarkGray
    if ([string]$arch -eq 'Arm64') {
        Write-Warn 'Windows on Arm: tools marked "x64 only" in swag/windows/scoop run under emulation (see the README).'
    }
}

###############################################################################
# OPTIONS
###############################################################################

if ($Help) {
    Show-Usage
    exit 0
}

$Only = @($Only | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ })
$unknownStages = @($Only | Where-Object { $Stages -notcontains $_ })
if ($unknownStages.Count -gt 0) {
    Write-Host ('Unknown stage: {0}. Stages: {1}' -f ($unknownStages -join ', '), ($Stages -join ', '))
    exit 2
}

function Test-Stage {
    param([Parameter(Mandatory)][string]$Name)
    ($Only.Count -eq 0) -or ($Only -contains $Name)
}

###############################################################################
# POWERSHELL 7: Windows PowerShell 5.1 installs it, then hands over
###############################################################################

if ($PSVersionTable.PSVersion.Major -lt 7) {
    $pwsh = Get-Command -Name pwsh -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $pwsh -and -not $Check) {
        if (-not (Test-Winget)) {
            Write-Fail 'winget not found. Install "App Installer" from the Microsoft Store, then run this again.'
            exit 1
        }
        Write-Step 'Installing PowerShell 7 with winget...'
        & winget install --exact --id Microsoft.PowerShell --source winget --accept-package-agreements --accept-source-agreements --disable-interactivity
        Sync-SessionPath
        $pwsh = Get-Command -Name pwsh -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    }
    if (-not $pwsh) {
        if ($Check) { Write-Warn 'PowerShell 7 is not installed yet, so nothing else is either. Run .\bootstrap.ps1 to install it all.' }
        else { Write-Fail 'PowerShell 7 did not install. Get it from https://aka.ms/powershell, then run this again.' }
        exit 1
    }
    $relaunch = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath) + @(ConvertTo-RelaunchArgument -BoundParameters $PSBoundParameters)
    & $pwsh.Source @relaunch
    exit $LASTEXITCODE
}

###############################################################################
# PATHS
###############################################################################

if (-not $SwagDir) { $SwagDir = Join-SpartaPath $PSScriptRoot 'swag' }
if (-not (Test-Path -LiteralPath $SwagDir -PathType Container)) {
    Write-Fail ('No swag folder at {0}' -f $SwagDir)
    exit 1
}
$SwagDir = (Resolve-Path -LiteralPath $SwagDir).ProviderPath
$WindowsDir = Join-SpartaPath $SwagDir 'windows'
if (-not $NodeVersion) { $NodeVersion = $env:NODE_VERSION }
if (-not $NodeVersion) { $NodeVersion = '20' }

###############################################################################
# CHECK: read-only (.\bootstrap.ps1 -Check)
###############################################################################

if ($Check) {
    Write-Title 'Checking this PC against sparta (nothing gets installed)...'
    if (-not $script:OnWindows) {
        Write-Warn 'This is not Windows, so winget, scoop and the Windows parts show as missing.'
    }
    if (Invoke-SpartaCheck -SwagDir $SwagDir) {
        Write-Host ''
        Write-Host ("  All set. You're in formation! {0}" -f $script:Glyph.Lemon)
        Write-Host ''
        exit 0
    }
    Write-Host ''
    Write-Host "  Run .\bootstrap.ps1 to install what's missing."
    Write-Host ''
    exit 1
}

###############################################################################
# PREFLIGHT
###############################################################################

if (-not $script:OnWindows) {
    Write-Fail 'bootstrap.ps1 sets up Windows. On a Mac, run ./slay.'
    exit 1
}

if ((Test-Elevated) -and -not $AllowElevated) {
    Write-Fail 'Please run this from a normal PowerShell window, not "Run as administrator".'
    Write-Muted 'scoop and some app installers refuse admin shells, and per-user installs would land'
    Write-Muted 'in the wrong place. Installers that need admin ask for it themselves.'
    Write-Muted 'To run elevated anyway (CI runners): .\bootstrap.ps1 -AllowElevated'
    exit 1
}

# The run is saved to ~\slay.log, like `./slay 2>&1 | tee ~/slay.log`.
$logFile = Join-SpartaPath $HOME 'slay.log'
try { Start-Transcript -Path $logFile -Force | Out-Null }
catch { Write-Verbose ('No transcript: {0}' -f $_) }

$exitCode = 0
try {
    Show-Banner

    ###########################################################################
    # CHECK: Internet
    ###########################################################################
    Write-Chapter 'Checking internet connection...'
    if (Test-Internet) {
        Write-Ok 'Internet connection'
    }
    else {
        Write-Fail 'Please check your internet connection'
        throw 'no internet connection'
    }

    $policy = Get-SessionExecutionPolicy
    if (@('Restricted', 'AllSigned') -contains $policy) {
        Write-Warn ('Execution policy is {0}, so your PowerShell profile will not load. Fix it with:' -f $policy)
        Write-Muted '    Set-ExecutionPolicy -Scope CurrentUser RemoteSigned'
    }

    ###########################################################################
    # INSTALL: package managers
    ###########################################################################
    Write-Chapter 'Installing package managers...'

    if (Test-Winget) {
        Write-Skip 'winget already installed. Skipped.'
    }
    else {
        Write-Warn 'winget not found: install "App Installer" from the Microsoft Store, then re-run. Skipping winget apps.'
        $script:Failed.Add('winget (App Installer from the Microsoft Store)')
    }

    # scoop's buckets are git repositories, so git comes first. The README
    # installs git before cloning sparta; this is the fallback.
    if (Test-CommandOnPath -Name 'git') {
        Write-Skip 'git already installed. Skipped.'
    }
    elseif (Test-Winget) {
        Install-WingetApp -Entry 'Git.Git::Git'
        Sync-SessionPath
    }

    if ((Test-Stage 'scoop') -and (Install-Scoop)) {
        foreach ($entry in Get-SwagList -Path (Join-SpartaPath $WindowsDir 'buckets')) {
            Install-ScoopBucket -Entry $entry
        }
    }

    ###########################################################################
    # INSTALL: scoop CLI tools
    ###########################################################################
    if ((Test-Stage 'scoop') -and (Test-Scoop)) {
        Write-Chapter 'Installing CLI tools with scoop...'
        foreach ($entry in Get-SwagList -Path (Join-SpartaPath $WindowsDir 'scoop')) {
            Install-ScoopTool -Entry $entry
        }
    }

    ###########################################################################
    # INSTALL: winget apps and Microsoft Store apps
    ###########################################################################
    $appNames = @(Get-InstalledAppName)

    if ((Test-Stage 'winget') -and (Test-Winget)) {
        Write-Chapter 'Installing apps with winget...'
        $installedIds = Get-WingetInstalledId -AcceptSourceAgreements
        foreach ($entry in Get-SwagList -Path (Join-SpartaPath $WindowsDir 'winget')) {
            Install-WingetApp -Entry $entry -InstalledId $installedIds -AppName $appNames
        }
    }

    if ((Test-Stage 'msstore') -and (Test-Winget)) {
        Write-Chapter 'Installing apps from the Microsoft Store...'
        foreach ($entry in Get-SwagList -Path (Join-SpartaPath $WindowsDir 'msstore')) {
            Install-WingetApp -Entry $entry -Source 'msstore' -AppName $appNames
        }
    }

    Sync-SessionPath

    ###########################################################################
    # CLEAN: scoop files
    ###########################################################################
    if ((Test-Stage 'scoop') -and (Test-Scoop)) {
        Write-Chapter 'Cleaning up scoop files...'
        Invoke-Scoop -Argument @('cleanup', '--all')
        Invoke-Scoop -Argument @('cache', 'rm', '--all')
        Write-Ok 'Old versions and downloads removed'
    }

    ###########################################################################
    # INSTALL: Node via fnm (fnm itself comes from swag/windows/scoop)
    ###########################################################################
    if (Test-Stage 'node') {
        Write-Chapter 'Setting up Node with fnm...'
        Install-Node -Version $NodeVersion
    }

    ###########################################################################
    # INSTALL: npm packages (shared with the Mac)
    ###########################################################################
    if (Test-Stage 'npm') {
        Write-Chapter 'Installing npm packages...'
        $null = Import-FnmEnv
        if (Test-CommandOnPath -Name 'npm') {
            $installedPackages = @(Get-NpmGlobalPackage)
            foreach ($entry in Get-SwagList -Path (Join-SpartaPath $SwagDir 'npm')) {
                Install-NpmPackage -Entry $entry -Installed $installedPackages
            }
        }
        else {
            Write-Warn 'npm not found (no Node yet). Skipping.'
        }
    }

    ###########################################################################
    # INSTALL: Python CLI tools (swag/pipx, shared, and swag/windows/uv)
    ###########################################################################
    if (Test-Stage 'python') {
        Write-Chapter 'Installing Python CLI tools with uv...'
        if (Test-CommandOnPath -Name 'uv') {
            $installedTools = @(Get-UvTool)
            $tools = @(Get-SwagList -Path (Join-SpartaPath $SwagDir 'pipx')) + @(Get-SwagList -Path (Join-SpartaPath $WindowsDir 'uv'))
            foreach ($tool in $tools) {
                Install-UvTool -Name $tool -Installed $installedTools
            }
        }
        else {
            Write-Warn 'uv not found (it comes from swag/windows/scoop). Skipping.'
        }
    }

    ###########################################################################
    # INSTALL: PowerShell modules
    ###########################################################################
    if (Test-Stage 'modules') {
        Write-Chapter 'Installing PowerShell modules...'
        foreach ($name in Get-SwagList -Path (Join-SpartaPath $WindowsDir 'psmodules')) {
            Install-PSModuleItem -Name $name
        }
    }

    ###########################################################################
    # SETTINGS: Windows (each asked once; Developer Mode first, so the configs
    # below can be real links)
    ###########################################################################
    if (Test-Stage 'settings') {
        Write-Chapter 'Turning on Windows settings...'
        Install-WindowsSetting
    }

    ###########################################################################
    # CONFIGURE: profile, git and tool configs
    ###########################################################################
    if (Test-Stage 'configs') {
        Write-Chapter 'Wiring up shell, git and tool configs...'
        $conflict = @{ All = $null }
        if ($OnConflict -ne 'Ask') { $conflict.All = $OnConflict.ToLowerInvariant() }
        $copyRecord = Read-CopyRecord

        # One stable path for everything below: ~\.config\sparta -> this repo's swag.
        Write-Step 'Linking ~\.config\sparta...'
        $null = Install-SpartaLink -Source $SwagDir -Destination (Get-SpartaHome) -Conflict $conflict -CopyRecord $copyRecord -Directory

        Write-Step 'PowerShell profile...'
        Add-SpartaBlock -Path $PROFILE.CurrentUserAllHosts -Body $script:ProfileBlockBody
        Install-SecretsFile -Template (Join-SpartaPath $SwagDir 'dotfiles' 'secrets.example')

        Write-Step 'Git...'
        Install-GitConfig

        Write-Step 'Tool configs (starship, atuin, espanso, git ignore, Windows Terminal)...'
        $espansoChanged = $false
        foreach ($link in Get-SpartaLink) {
            $changed = Install-SpartaLink -Source $link.Source -Destination $link.Destination -Conflict $conflict -CopyRecord $copyRecord
            if ($changed -and $link.Source -match 'espanso') { $espansoChanged = $true }
        }
        Save-CopyRecord -Record $copyRecord
        if ($espansoChanged -and (Test-CommandOnPath -Name 'espanso')) {
            & espanso restart *> $null
            Write-Ok 'espanso restarted with the new config'
        }
        Write-Muted 'Windows Terminal: pick "PowerShell 7 (sparta)" in Settings > Startup > Default profile.'
    }

    ###########################################################################
    # OPTIONAL: Customizations
    ###########################################################################
    if (Test-Stage 'hotsauce') {
        Write-Chapter 'Adding hot sauce...'
        $hotSauce = Join-SpartaPath $HOME '.hot-sauce.ps1'
        if (Test-Path -LiteralPath $hotSauce -PathType Leaf) {
            if (Read-YesNo -Question 'Do you want to add hot sauce?' -Default 'Y') {
                . $hotSauce
                Write-Host ''
                Write-Host '  You got hot sauce in your bag. Swag.'
            }
            else {
                Write-Skip 'Hot sauce declined. Skipped.'
            }
        }
        else {
            Write-Warn 'No ~\.hot-sauce.ps1 found. Skipping.'
        }
    }

    ###########################################################################
    # VERIFY: the same read-only check as .\bootstrap.ps1 -Check
    ###########################################################################
    Write-Chapter 'Checking the result...'
    if (-not (Invoke-SpartaCheck -SwagDir $SwagDir)) {
        Write-Warn 'Some items are still missing (see above). Re-run .\bootstrap.ps1 or .\bootstrap.ps1 -Check.'
    }

    if ($script:Failed.Count -gt 0) {
        Write-Chapter 'These failed to install...'
        foreach ($item in $script:Failed) { Write-Fail $item }
        Write-Host ''
        Write-Host '  Everything else finished. Fix these, then re-run .\bootstrap.ps1.'
        $exitCode = 1
    }

    Write-Lemonated
}
catch {
    Write-Host ''
    Write-Host ('   Formation failed: {0}' -f $_) -ForegroundColor Red
    $exitCode = 1
}
finally {
    try { Stop-Transcript | Out-Null }
    catch { Write-Verbose 'No transcript to stop.' }
}

exit $exitCode
