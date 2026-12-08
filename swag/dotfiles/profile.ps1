# sparta: PowerShell 7 setup, the Windows twin of shellrc.zsh. Your profile
# ($PROFILE.CurrentUserAllHosts) loads this file; bootstrap.ps1 adds the line.
# Safe to load more than once. API keys go in ~\.secrets, never in here.
# ASCII only: Windows PowerShell 5.1 reads files without a BOM as ANSI.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingInvokeExpression', '', Justification = 'fnm, atuin, starship and zoxide print PowerShell code that sets them up; running it is how they load, as eval does in shellrc.zsh.')]
param()

# PowerShell 7 only. Windows PowerShell 5.1 has its own profile path anyway.
if ($PSVersionTable.PSVersion.Major -lt 7) { return }

# Secrets: API keys and tokens, private to this computer (template:
# secrets.example). Only `export NAME="value"` lines are read, into this
# session only. The file is never run, and nothing is saved with setx.
function ConvertFrom-SpartaSecret {
    param([string[]]$Line)
    $pattern = '^\s*export\s+([A-Za-z_][A-Za-z0-9_]*)=(?:"([^"]*)"|''([^'']*)''|([^\s#"'']*))\s*(?:#.*)?$'
    foreach ($l in $Line) {
        if ($l.TrimEnd("`r") -match $pattern) {
            $value = $Matches[2] + $Matches[3] + $Matches[4]
            if ($value) { [pscustomobject]@{ Name = $Matches[1]; Value = $value } }
        }
    }
}

function Import-SpartaSecret {
    param([string]$Path = (Join-Path $HOME '.secrets'))
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    foreach ($secret in ConvertFrom-SpartaSecret -Line (Get-Content -LiteralPath $Path)) {
        Set-Item -LiteralPath ('Env:{0}' -f $secret.Name) -Value $secret.Value
    }
}
Import-SpartaSecret

# PATH extra, added once: uv's tools (swag/pipx, swag/windows/uv).
$spartaLocalBin = [IO.Path]::Combine($HOME, '.local', 'bin')
if (($env:PATH -split [IO.Path]::PathSeparator) -notcontains $spartaLocalBin) {
    $env:PATH = $env:PATH + [IO.Path]::PathSeparator + $spartaLocalBin
}
Remove-Variable -Name spartaLocalBin

# Node via fnm (nvm on the Mac). Switches version on cd when a folder has
# .nvmrc or .node-version.
if (Get-Command -Name fnm -CommandType Application -ErrorAction SilentlyContinue) {
    fnm env --use-on-cd --shell powershell | Out-String | Invoke-Expression
}

# mise is installed but deliberately NOT activated, as on the Mac. Use it per
# command instead, e.g. `mise exec python@3.12 -- python`.

# awake's argument in seconds: 3h -> 10800, 45m -> 2700, 600 -> 600, and
# nothing -> $null (until Ctrl-C). Anything else is an error.
function ConvertTo-AwakeSecond {
    param([string]$Duration)
    if (-not $Duration) { return $null }
    if ($Duration -notmatch '^(\d+)([hms]?)$') { throw 'usage: awake [3h | 45m | 600]  (no argument: until Ctrl-C)' }
    $number = [int64]$Matches[1]
    $unit = $Matches[2].ToLowerInvariant()
    if ($unit -eq 'h') { return $number * 3600 }
    if ($unit -eq 'm') { return $number * 60 }
    $number
}

# The rest is for interactive windows only, like zsh's [[ -o interactive ]]:
# PowerShell loads PSReadLine only when you can type.
if (Get-Module -Name PSReadLine) {
    Set-PSReadLineOption -EditMode Emacs   # Ctrl-A, Ctrl-E, Ctrl-K, Ctrl-W as in zsh
    try { Set-PSReadLineOption -PredictionSource History -ErrorAction Stop }
    catch { Write-Verbose 'History suggestions need a terminal that supports them.' }

    $env:BAT_THEME = 'ansi'   # also colours delta, git's pager

    # Order matters: atuin comes after fzf, so Ctrl-R is atuin's.
    $spartaHasAtuin = [bool](Get-Command -Name atuin -CommandType Application -ErrorAction SilentlyContinue)
    if ((Get-Command -Name fzf -CommandType Application -ErrorAction SilentlyContinue) -and (Get-Module -ListAvailable -Name PSFzf)) {
        Import-Module -Name PSFzf
        # Named explicitly: Emacs mode already uses Ctrl-T and Alt-C, and
        # PSFzf leaves keys that are taken alone unless told.
        Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordSetLocation 'Alt+c'   # Ctrl-T files, Alt-C folders
        if (-not $spartaHasAtuin) { Set-PsFzfOption -PSReadlineChordReverseHistory 'Ctrl+r' }
    }
    if ($spartaHasAtuin -and -not (Get-Module -Name Atuin)) {
        atuin init powershell --disable-up-arrow | Out-String | Invoke-Expression   # Ctrl-R history search
    }
    Remove-Variable -Name spartaHasAtuin

    if (Get-Command -Name starship -CommandType Application -ErrorAction SilentlyContinue) {
        Invoke-Expression (& starship init powershell)   # prompt
    }

    if (Get-Command -Name eza -CommandType Application -ErrorAction SilentlyContinue) {
        function ll { eza -la --git @args }
        function lt { eza --tree --level=2 @args }
    }
    if (Get-Command -Name lazygit -CommandType Application -ErrorAction SilentlyContinue) {
        Set-Alias -Name lg -Value lazygit
    }

    # Mac habits. trash and watch only exist when their tool does, like
    # `command -v` in shellrc.zsh.
    if (Get-Command -Name recycle-bin -CommandType Application -ErrorAction SilentlyContinue) {
        function trash { recycle-bin @args }   # to the Recycle Bin, undoable
    }
    if (Get-Command -Name viddy -CommandType Application -ErrorAction SilentlyContinue) {
        function watch { viddy @args }   # re-run a command every few seconds
    }

    if ($IsWindows) {
        Set-Alias -Name pbcopy -Value Set-Clipboard
        Set-Alias -Name pbpaste -Value Get-Clipboard

        # open . / open file.pdf / open https://...: like the Mac's open.
        function open {
            param([Parameter(ValueFromRemainingArguments)][string[]]$Target)
            if (-not $Target) { $Target = @('.') }
            foreach ($t in $Target) {
                if (Test-Path -LiteralPath $t) { Invoke-Item -LiteralPath $t }
                else { Start-Process -FilePath $t }
            }
        }

        # which <command>: the program's path, like the Mac's which.
        function which {
            param([Parameter(Mandatory)][string]$Name)
            Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
        }

        # awake [3h | 45m | 600]: keep this PC awake while it runs, as
        # caffeinate -dims does on the Mac; no argument = until Ctrl-C. Locking
        # the screen is fine; closing the lid follows your lid setting. Nothing
        # is changed for good: Windows forgets the request when it ends.
        function awake {
            param([string]$Duration)
            try { $seconds = ConvertTo-AwakeSecond -Duration $Duration }
            catch {
                Write-Host $_.Exception.Message -ForegroundColor Red
                return
            }
            if (-not ('Sparta.Power' -as [type])) {
                Add-Type -Namespace Sparta -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);'
            }
            # ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED
            [void][Sparta.Power]::SetThreadExecutionState([uint32]2147483651)
            try {
                if ($null -eq $seconds) {
                    Write-Host 'Keeping this PC awake. Ctrl-C to stop.'
                    while ($true) { Start-Sleep -Seconds 60 }
                }
                Write-Host ('Keeping this PC awake for {0}. Ctrl-C to stop.' -f $Duration)
                Start-Sleep -Seconds $seconds
            }
            finally {
                [void][Sparta.Power]::SetThreadExecutionState([uint32]2147483648)   # ES_CONTINUOUS: back to normal
            }
        }
    }

    # zoxide hooks the prompt, so it has to come last.
    if (Get-Command -Name zoxide -CommandType Application -ErrorAction SilentlyContinue) {
        Invoke-Expression (& { (zoxide init powershell | Out-String) })   # z <folder>
    }
}
