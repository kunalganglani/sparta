# Runs bootstrap.ps1 itself in a child PowerShell. On Windows -Check reads your
# real setup (it only reads); elsewhere it gets an empty home folder, so the
# test can also prove that -Check writes nothing.

BeforeAll {
    $script:Bootstrap = Join-Path $PSScriptRoot '../bootstrap.ps1'
    $script:Pwsh = (Get-Process -Id $PID).Path

    function Invoke-Bootstrap {
        param([string[]]$Argument, [string]$HomeDir)
        $oldHome = $env:HOME
        try {
            if ($HomeDir) { $env:HOME = $HomeDir }
            $output = & $script:Pwsh -NoProfile -NonInteractive -File $script:Bootstrap @Argument 2>&1 | Out-String
            [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $output }
        }
        finally { $env:HOME = $oldHome }
    }
}

Describe 'bootstrap.ps1' {
    It 'parses without errors' {
        $errors = $null
        $null = [System.Management.Automation.Language.Parser]::ParseFile($script:Bootstrap, [ref]$null, [ref]$errors)
        $errors | Should -BeNullOrEmpty
    }

    It 'prints usage for -Help' {
        $r = Invoke-Bootstrap -Argument @('-Help')
        $r.ExitCode | Should -Be 0
        $r.Output | Should -Match 'bootstrap.ps1 -Check'
    }

    It 'rejects an unknown stage' {
        $r = Invoke-Bootstrap -Argument @('-Only', 'scoop,nope')
        $r.ExitCode | Should -Be 2
        $r.Output | Should -Match 'Unknown stage: nope'
    }

    It 'refuses to install anything outside Windows' -Skip:($IsWindows -eq $true) {
        $r = Invoke-Bootstrap -Argument @() -HomeDir (Join-Path $TestDrive 'home-run')
        $r.ExitCode | Should -Be 1
        $r.Output | Should -Match 'run ./slay'
    }

    Context '-Check' {
        BeforeAll {
            $script:CheckHome = Join-Path $TestDrive 'home-check'
            New-Item -ItemType Directory -Path $script:CheckHome -Force | Out-Null
            # PowerShell itself writes caches to a new home folder; those
            # don't count, so start from what a bare `pwsh -Command exit` leaves.
            $oldHome = $env:HOME
            try {
                $env:HOME = $script:CheckHome
                & $script:Pwsh -NoProfile -NonInteractive -Command 'exit' | Out-Null
            }
            finally { $env:HOME = $oldHome }
            $script:Before = @(Get-ChildItem -LiteralPath $script:CheckHome -Force -Recurse | ForEach-Object FullName)
            $script:Result = Invoke-Bootstrap -Argument @('-Check') -HomeDir $script:CheckHome
        }

        It 'finishes without an error and says what is missing' {
            $script:Result.Output | Should -Not -Match 'Formation failed|Exception|at line:'
            if ($script:Result.ExitCode -ne 0) {
                $script:Result.Output | Should -Match 'missing|not found'
            }
        }

        It 'exits 1 on a machine that was never set up' -Skip:($IsWindows -eq $true) {
            $script:Result.ExitCode | Should -Be 1
            $script:Result.Output | Should -Match 'winget not found'
            $script:Result.Output | Should -Match 'scoop not found'
        }

        It 'writes nothing to the home folder' -Skip:($IsWindows -eq $true) {
            $after = @(Get-ChildItem -LiteralPath $script:CheckHome -Force -Recurse | ForEach-Object FullName)
            (@($after | Where-Object { $script:Before -notcontains $_ }) -join ', ') | Should -BeExactly ''
        }
    }
}

Describe 'PowerShell files' {
    It 'are ASCII-only (Windows PowerShell 5.1 reads files without a BOM as ANSI)' {
        $root = Join-Path $PSScriptRoot '..'
        $files = Get-ChildItem -LiteralPath $root -Recurse -File -Include '*.ps1', '*.psd1' | Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' }
        $bad = foreach ($f in $files) {
            $bytes = [IO.File]::ReadAllBytes($f.FullName)
            if (@($bytes | Where-Object { $_ -gt 127 }).Count -gt 0) { $f.Name }
        }
        ($bad -join ', ') | Should -BeExactly ''
    }
}
