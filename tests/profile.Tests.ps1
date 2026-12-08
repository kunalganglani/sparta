# Tests for swag/dotfiles/profile.ps1, the PowerShell 7 profile. The helper
# functions are loaded on their own (nothing else in the profile runs), and
# the whole profile is loaded once in a child PowerShell with a fake home.

BeforeAll {
    $script:ProfileFile = Join-Path $PSScriptRoot '../swag/dotfiles/profile.ps1'
    $script:Pwsh = (Get-Process -Id $PID).Path

    # Define just the profile's functions, without running the rest of it.
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($script:ProfileFile, [ref]$null, [ref]$null)
    $functions = $ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)
    foreach ($f in $functions) {
        if ($f.Name -in 'ConvertFrom-SpartaSecret', 'ConvertTo-AwakeSecond') {
            . ([scriptblock]::Create($f.Extent.Text))
        }
    }
}

Describe 'profile.ps1' {
    It 'parses without errors' {
        $errors = $null
        $null = [System.Management.Automation.Language.Parser]::ParseFile($script:ProfileFile, [ref]$null, [ref]$errors)
        $errors | Should -BeNullOrEmpty
    }
}

Describe 'ConvertFrom-SpartaSecret' {
    It 'reads double-quoted, single-quoted and bare values' {
        $s = @(ConvertFrom-SpartaSecret -Line @('export A="one two"', "export B='three'", 'export C=four'))
        $s.Name | Should -Be @('A', 'B', 'C')
        $s.Value | Should -Be @('one two', 'three', 'four')
    }

    It 'skips comments, blanks, empty values and anything that is not an export' {
        $lines = @('# export X="no"', '', 'export EMPTY=""', 'OTHER=1', 'echo hi', '  # comment', 'export 9BAD=1')
        @(ConvertFrom-SpartaSecret -Line $lines).Count | Should -Be 0
    }

    It 'allows a trailing comment and Windows line endings' {
        $s = @(ConvertFrom-SpartaSecret -Line @("export KEY=`"abc`"   # from the dashboard`r"))
        $s[0].Value | Should -BeExactly 'abc'
    }

    It 'never runs anything: $(...), backticks and $VARS stay plain text' {
        $s = @(ConvertFrom-SpartaSecret -Line @('export CMD="$(rm -rf ~)"', 'export TICK=`whoami`', "export LIT='`$HOME'"))
        $s.Value | Should -BeExactly @('$(rm -rf ~)', '`whoami`', '$HOME')
    }
}

Describe 'ConvertTo-AwakeSecond' {
    It 'turns 3h, 45m, 600 and 600s into seconds' {
        ConvertTo-AwakeSecond -Duration '3h' | Should -Be 10800
        ConvertTo-AwakeSecond -Duration '45m' | Should -Be 2700
        ConvertTo-AwakeSecond -Duration '600' | Should -Be 600
        ConvertTo-AwakeSecond -Duration '600s' | Should -Be 600
    }

    It 'means "until Ctrl-C" with no argument' {
        ConvertTo-AwakeSecond -Duration '' | Should -BeNullOrEmpty
    }

    It 'rejects anything else with the usage line' {
        { ConvertTo-AwakeSecond -Duration '3 hours' } | Should -Throw '*usage: awake*'
        { ConvertTo-AwakeSecond -Duration '-5m' } | Should -Throw '*usage: awake*'
    }
}

Describe 'Loading the profile' {
    BeforeAll {
        $script:FakeHome = Join-Path $TestDrive 'home'
        New-Item -ItemType Directory -Path $script:FakeHome -Force | Out-Null
        $marker = Join-Path $TestDrive 'ran'
        Set-Content -LiteralPath (Join-Path $script:FakeHome '.secrets') -Value @(
            '# export COMMENTED="no"',
            'export SPARTA_TEST_KEY="sk-test-123"',
            ('export SPARTA_TEST_CMD="$(New-Item {0})"' -f $marker)
        )
        $command = '. {0}; . {0}; $env:SPARTA_TEST_KEY; (($env:PATH -split [IO.Path]::PathSeparator) -eq [IO.Path]::Combine($HOME, ".local", "bin")).Count' -f ("'" + $script:ProfileFile + "'")
        $oldHome = $env:HOME
        try {
            $env:HOME = $script:FakeHome
            $script:Output = @(& $script:Pwsh -NoProfile -NonInteractive -Command $command 2>&1)
            $script:ExitCode = $LASTEXITCODE
        }
        finally { $env:HOME = $oldHome }
        $script:Marker = $marker
    }

    It 'loads twice without errors' {
        $script:ExitCode | Should -Be 0
        ($script:Output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }) | Should -BeNullOrEmpty
    }

    It 'puts secrets in the environment and never runs the file' {
        $script:Output[0] | Should -Be 'sk-test-123'
        Test-Path -LiteralPath $script:Marker | Should -BeFalse
    }

    It 'adds ~/.local/bin to PATH once, however often it loads' {
        $script:Output[-1] | Should -Be '1'
    }

    It 'loads the interactive part (PSReadLine) even with none of the tools installed' {
        $command = 'Import-Module PSReadLine; . {0}; . {0}; (Get-PSReadLineOption).EditMode' -f ("'" + $script:ProfileFile + "'")
        $oldHome = $env:HOME
        try {
            $env:HOME = $script:FakeHome
            $out = @(& $script:Pwsh -NoProfile -NonInteractive -Command $command 2>&1)
        }
        finally { $env:HOME = $oldHome }
        $LASTEXITCODE | Should -Be 0
        ($out | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }) | Should -BeNullOrEmpty
        $out[-1] | Should -Be 'Emacs'
    }
}
