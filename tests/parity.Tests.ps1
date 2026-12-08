# Every item in the Mac lists (swag/brews, swag/casks, swag/apps) needs a
# Windows decision: a line in a swag/windows list tagged "mac: kind/name", or
# a reason in swag/windows/not-ported. Add a brew without deciding its
# Windows fate and this goes red.
#
# Run from the repo root: Invoke-Pester ./tests (see the README for a Docker
# one-liner on a Mac without PowerShell).

BeforeAll {
    . (Join-Path $PSScriptRoot '../twirl.ps1')
    $script:SwagDir = Join-Path $PSScriptRoot '../swag'
    $script:WindowsDir = Join-Path $script:SwagDir 'windows'
    $script:Report = Get-ParityReport -SwagDir $script:SwagDir

    # Raw lines that have an entry, with their comment, for format checks.
    function Get-ListLine {
        param([string]$Name)
        foreach ($line in Get-Content -LiteralPath (Join-Path $script:WindowsDir $Name)) {
            $parts = $line -split '#', 2
            if (-not $parts[0].Trim()) { continue }
            $comment = ''
            if ($parts.Count -gt 1) { $comment = $parts[1].Trim() }
            [pscustomobject]@{ Entry = $parts[0].Trim(); Comment = $comment }
        }
    }
}

Describe 'Windows parity with the Mac lists' {
    It 'reads all three Mac lists' {
        @($script:Report.MacItems | Where-Object { $_ -like 'brew/*' }).Count | Should -BeGreaterThan 50
        @($script:Report.MacItems | Where-Object { $_ -like 'cask/*' }).Count | Should -BeGreaterThan 30
        @($script:Report.MacItems | Where-Object { $_ -like 'app/*' }).Count | Should -BeGreaterThan 3
    }

    It 'gives every Mac item a Windows line or a not-ported reason' {
        ($script:Report.Unmapped -join ', ') | Should -BeExactly '' -Because 'each of these needs a "mac:" tag in swag/windows or a line in swag/windows/not-ported'
    }

    It 'only tags Mac items that exist' {
        ($script:Report.UnknownTags -join ', ') | Should -BeExactly '' -Because 'a "mac:" tag must name an item in swag/brews, swag/casks or swag/apps'
    }

    It 'lists only real Mac items as not ported' {
        ($script:Report.UnknownNotPorted -join ', ') | Should -BeExactly ''
    }

    It 'gives every not-ported item a reason' {
        ($script:Report.NoReason -join ', ') | Should -BeExactly ''
    }

    It 'never installs a not-ported item' {
        ($script:Report.Both -join ', ') | Should -BeExactly ''
    }
}

Describe 'Windows list format' {
    It 'says on every line what it is for ("mac: ..." or "windows only: ...")' {
        $bad = foreach ($list in $script:WindowsLists) {
            Get-ListLine -Name $list | Where-Object { $_.Comment -notmatch '^(mac|windows only):' } | ForEach-Object { '{0}: {1}' -f $list, $_.Entry }
        }
        ($bad -join ', ') | Should -BeExactly ''
    }

    It 'has no duplicate entries in a list' {
        $dupes = foreach ($list in @($script:WindowsLists) + 'buckets', 'not-ported') {
            Get-SwagList -Path (Join-Path $script:WindowsDir $list) | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { '{0}: {1}' -f $list, $_.Name }
        }
        ($dupes -join ', ') | Should -BeExactly ''
    }

    It 'uses winget ids (Publisher.Package, optional ::Name)' {
        $bad = Get-SwagList -Path (Join-Path $script:WindowsDir 'winget') | Where-Object { $_ -notmatch '^[A-Za-z0-9][\w-]*(\.[\w+-]+)+(::[^:]+)?$' }
        ($bad -join ', ') | Should -BeExactly ''
    }

    It 'uses Store product ids (9... or XP...) with a name' {
        $bad = Get-SwagList -Path (Join-Path $script:WindowsDir 'msstore') | Where-Object { $_ -cnotmatch '^(9[0-9A-Z]{11}|XP[0-9A-Z]{12})::\S.*$' }
        ($bad -join ', ') | Should -BeExactly ''
    }

    It 'gives every scoop tool a bucket (bucket/name, optional ::command)' {
        $bad = Get-SwagList -Path (Join-Path $script:WindowsDir 'scoop') | Where-Object { $_ -notmatch '^[\w-]+/[\w.@+-]+(::[\w.+-]+)?$' }
        ($bad -join ', ') | Should -BeExactly ''
    }

    It 'adds every bucket the scoop list uses' {
        $known = @('main') + @(Get-SwagList -Path (Join-Path $script:WindowsDir 'buckets') | ForEach-Object { (Split-SwagEntry -Entry $_).Key })
        $missing = Get-SwagList -Path (Join-Path $script:WindowsDir 'scoop') | ForEach-Object { (Split-ScoopEntry -Entry $_).Bucket } | Sort-Object -Unique | Where-Object { $known -notcontains $_ }
        ($missing -join ', ') | Should -BeExactly ''
    }

    It 'uses plain package names for uv and PowerShell modules' {
        $bad = foreach ($list in 'uv', 'psmodules') {
            Get-SwagList -Path (Join-Path $script:WindowsDir $list) | Where-Object { $_ -notmatch '^[\w.-]+$' }
        }
        ($bad -join ', ') | Should -BeExactly ''
    }

    It 'writes not-ported items as kind/name' {
        $bad = Get-SwagList -Path (Join-Path $script:WindowsDir 'not-ported') | Where-Object { $_ -notmatch '^(brew|cask|app)/\S+$' }
        ($bad -join ', ') | Should -BeExactly ''
    }
}

Describe 'Get-ParityReport' {
    BeforeAll {
        $script:Fake = Join-Path $TestDrive 'swag'
        New-Item -ItemType Directory -Path (Join-Path $script:Fake 'windows') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $script:Fake 'brews') -Value @('# formulae', 'fd   # find', 'newtool', 'tmux')
        Set-Content -LiteralPath (Join-Path $script:Fake 'casks') -Value @('figma::Figma')
        Set-Content -LiteralPath (Join-Path $script:Fake 'apps') -Value @('409203825::Numbers')
        Set-Content -LiteralPath (Join-Path $script:Fake 'windows/scoop') -Value @('main/fd   # mac: brew/fd', '# main/newtool   # mac: brew/newtool', 'main/old   # mac: brew/gone')
        Set-Content -LiteralPath (Join-Path $script:Fake 'windows/winget') -Value @('Figma.Figma::Figma   # mac: cask/figma, brew/tmux')
        Set-Content -LiteralPath (Join-Path $script:Fake 'windows/not-ported') -Value @('brew/tmux   # Windows Terminal panes', 'app/409203825', 'cask/nothere   # gone')
        $script:FakeReport = Get-ParityReport -SwagDir $script:Fake
    }

    It 'catches a new Mac item with no Windows decision (a commented-out line does not count)' {
        $script:FakeReport.Unmapped | Should -Be @('brew/newtool')
    }

    It 'catches tags and not-ported lines for Mac items that are gone' {
        $script:FakeReport.UnknownTags | Should -Be @('brew/gone (scoop, line 3)')
        $script:FakeReport.UnknownNotPorted | Should -Be @('cask/nothere')
    }

    It 'catches a not-ported item without a reason, and one that is also installed' {
        $script:FakeReport.NoReason | Should -Be @('app/409203825')
        $script:FakeReport.Both | Should -Be @('brew/tmux')
    }
}

Describe 'Known traps' {
    BeforeAll {
        $script:Scoop = @(Get-SwagList -Path (Join-Path $script:WindowsDir 'scoop'))
    }

    It 'installs charmbracelet gum as main/charm-gum, not main/gum (a Gradle and Maven wrapper)' {
        $script:Scoop | Should -Contain 'main/charm-gum::gum'
        @($script:Scoop | Where-Object { $_ -match '^main/gum(::|$)' }).Count | Should -Be 0
    }

    It 'replaces the macOS-only trash with recycle-bin' {
        @($script:Scoop | Where-Object { $_ -match '/trash(::|$)' }).Count | Should -Be 0
        $script:Scoop | Should -Contain 'main/recycle-bin'
    }

    It 'gets Dagu from its own bucket' {
        $script:Scoop | Should -Contain 'dagu/dagu'
        Get-SwagList -Path (Join-Path $script:WindowsDir 'buckets') | Should -Contain 'dagu::https://github.com/dagucloud/scoop-bucket'
    }
}
