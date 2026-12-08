# Unit tests for twirl.ps1: the pure logic of bootstrap.ps1, with winget,
# scoop, npm and uv mocked so they run on any OS. Run: Invoke-Pester ./tests

BeforeAll {
    . (Join-Path $PSScriptRoot '../twirl.ps1')
    # Keep the test output readable: the helpers print a lot.
    Mock Write-Host {}
}

Describe 'Get-SwagList' {
    It 'skips blank lines and comments, whole-line or trailing, and trims' {
        $file = Join-Path $TestDrive 'list'
        Set-Content -LiteralPath $file -Value @('# header', '', '   fd   # find', "`t", 'main/ripgrep::rg  ', '#  commented-out')
        Get-SwagList -Path $file | Should -Be @('fd', 'main/ripgrep::rg')
    }

    It 'copes with CRLF line endings (a list edited in Notepad)' {
        $file = Join-Path $TestDrive 'crlf'
        [IO.File]::WriteAllText($file, "bat`r`n# x`r`nfd   # find`r`n")
        Get-SwagList -Path $file | Should -Be @('bat', 'fd')
    }

    It 'returns nothing for a missing list' {
        @(Get-SwagList -Path (Join-Path $TestDrive 'nope')).Count | Should -Be 0
    }
}

Describe 'Split-SwagEntry and Split-ScoopEntry' {
    It 'splits key::Name and defaults the name to the key' {
        (Split-SwagEntry -Entry 'Google.Chrome::Google Chrome').Name | Should -Be 'Google Chrome'
        (Split-SwagEntry -Entry 'Google.Chrome::Google Chrome').Key | Should -Be 'Google.Chrome'
        (Split-SwagEntry -Entry 'Figma.Figma').Name | Should -Be 'Figma.Figma'
        (Split-SwagEntry -Entry '@anthropic-ai/claude-code::claude').Key | Should -Be '@anthropic-ai/claude-code'
    }

    It 'reads bucket, name and command from a scoop line' {
        $s = Split-ScoopEntry -Entry 'main/ripgrep::rg'
        $s.Bucket | Should -Be 'main'
        $s.Name | Should -Be 'ripgrep'
        $s.Command | Should -Be 'rg'
        $s.Id | Should -Be 'main/ripgrep'
    }

    It 'defaults the command to the name and the bucket to main' {
        (Split-ScoopEntry -Entry 'extras/lazygit').Command | Should -Be 'lazygit'
        (Split-ScoopEntry -Entry 'jq').Id | Should -Be 'main/jq'
        (Split-ScoopEntry -Entry 'nerd-fonts/CascadiaCode-NF').Bucket | Should -Be 'nerd-fonts'
    }
}

Describe 'ConvertTo-RelaunchArgument' {
    It 'passes switches by name, values as text and arrays joined with commas' {
        $bound = [ordered]@{ Check = [switch]$true; Only = @('scoop', 'configs'); SwagDir = 'C:\some folder\swag'; AllowElevated = [switch]$false }
        ConvertTo-RelaunchArgument -BoundParameters $bound | Should -Be @('-Check', '-Only', 'scoop,configs', '-SwagDir', 'C:\some folder\swag')
    }

    It 'returns nothing when no options were given' {
        @(ConvertTo-RelaunchArgument -BoundParameters @{}).Count | Should -Be 0
    }
}

Describe 'Merge-PathList' {
    It 'puts machine, then user, then session folders first, each once' {
        Merge-PathList -Machine 'C:\Windows;C:\Tools' -User 'C:\Users\me\scoop\shims;C:\tools\' -Current 'C:\Windows;C:\fnm\multishell' |
            Should -Be 'C:\Windows;C:\Tools;C:\Users\me\scoop\shims;C:\fnm\multishell'
    }
}

Describe 'Get-SessionExecutionPolicy' {
    It 'takes the first scope that sets a policy, ignoring the process' {
        $list = @(
            [pscustomobject]@{ Scope = 'MachinePolicy'; ExecutionPolicy = 'Undefined' },
            [pscustomobject]@{ Scope = 'UserPolicy'; ExecutionPolicy = 'Undefined' },
            [pscustomobject]@{ Scope = 'Process'; ExecutionPolicy = 'Bypass' },
            [pscustomobject]@{ Scope = 'CurrentUser'; ExecutionPolicy = 'Undefined' },
            [pscustomobject]@{ Scope = 'LocalMachine'; ExecutionPolicy = 'Restricted' }
        )
        Get-SessionExecutionPolicy -List $list | Should -Be 'Restricted'
    }

    It "falls back to PowerShell 7's default" {
        Get-SessionExecutionPolicy -List @([pscustomobject]@{ Scope = 'Process'; ExecutionPolicy = 'Bypass' }) | Should -Be 'RemoteSigned'
    }
}

Describe 'Read-YesNo' {
    It 'takes the default on Enter' {
        Mock Read-Answer { '' }
        Read-YesNo -Question 'Go?' -Default 'Y' | Should -BeTrue
        Read-YesNo -Question 'Go?' -Default 'N' | Should -BeFalse
    }

    It 'asks again until it gets y or n' {
        $script:answers = [System.Collections.Generic.Queue[string]]::new([string[]]@('maybe', 'no'))
        Mock Read-Answer { $script:answers.Dequeue() }
        Read-YesNo -Question 'Go?' | Should -BeFalse
        Should -Invoke Read-Answer -Times 2 -Exactly
    }
}

Describe 'winget decisions' {
    It 'reads ids from winget export JSON' {
        $json = '{"Sources":[{"Packages":[{"PackageIdentifier":"Git.Git"},{"PackageIdentifier":"Zoom.Zoom"}],"SourceDetails":{"Name":"winget"}}]}'
        ConvertFrom-WingetExport -Json $json | Should -Be @('Git.Git', 'Zoom.Zoom')
        @(ConvertFrom-WingetExport -Json '').Count | Should -Be 0
    }

    It 'matches app names as whole words only' {
        Test-NameInList -Name 'Zoom' -Names @('Zoom Workplace (64-bit)') | Should -BeTrue
        Test-NameInList -Name 'Loom' -Names @('Bloomberg Terminal') | Should -BeFalse
        Test-NameInList -Name 'Git' -Names @('GitHub Desktop') | Should -BeFalse
        Test-NameInList -Name 'PowerShell 7' -Names @('PowerShell 7-x64') | Should -BeTrue
    }

    It 'counts an app as installed by id, or by its ::Name in Settings > Apps' {
        $ids = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
        [void]$ids.Add('zoom.zoom')
        Test-WingetApp -Entry 'Zoom.Zoom::Zoom' -InstalledId $ids | Should -BeTrue
        Test-WingetApp -Entry 'Google.Chrome::Google Chrome' -InstalledId $ids -AppName @('Google Chrome') | Should -BeTrue
        Test-WingetApp -Entry 'Figma.Figma' -InstalledId $ids -AppName @('Figma.Figma') | Should -BeFalse
        Test-WingetApp -Entry 'Notion.Notion::Notion' -InstalledId $ids -AppName @() | Should -BeFalse
    }
}

Describe 'Install-WingetApp' {
    BeforeEach {
        $script:Failed.Clear()
    }

    It 'skips an app that is already installed, without calling winget' {
        Mock Invoke-Winget { 0 }
        Install-WingetApp -Entry 'Zoom.Zoom::Zoom' -AppName @('Zoom Workplace')
        Should -Invoke Invoke-Winget -Times 0 -Exactly
    }

    It 'tries a per-user install first' {
        Mock Invoke-Winget { 0 }
        Install-WingetApp -Entry 'Notion.Notion::Notion'
        Should -Invoke Invoke-Winget -Times 1 -Exactly -ParameterFilter { $Argument -contains '--scope' -and $Argument -contains 'user' }
        $script:Failed.Count | Should -Be 0
    }

    It 'falls back to the machine-wide installer when there is no per-user one' {
        Mock Invoke-Winget { 1 } -ParameterFilter { $Argument -contains '--scope' }
        Mock Invoke-Winget { 0 } -ParameterFilter { $Argument -notcontains '--scope' }
        Install-WingetApp -Entry 'Zoom.Zoom::Zoom'
        Should -Invoke Invoke-Winget -Times 2 -Exactly
        $script:Failed.Count | Should -Be 0
    }

    It 'trusts winget list over an odd exit code' {
        Mock Invoke-Winget { -1978335189 } -ParameterFilter { $Argument[0] -eq 'install' }
        Mock Invoke-Winget { 0 } -ParameterFilter { $Argument[0] -eq 'list' }
        Install-WingetApp -Entry 'Zoom.Zoom::Zoom'
        $script:Failed.Count | Should -Be 0
    }

    It 'records a failure and carries on when the app is still missing' {
        Mock Invoke-Winget { 1 }
        { Install-WingetApp -Entry 'Docker.DockerDesktop::Docker Desktop' } | Should -Not -Throw
        $script:Failed.Count | Should -Be 1
        $script:Failed[0] | Should -BeLike 'winget Docker.DockerDesktop*'
    }

    It 'installs Store apps without a scope, after asking the Store source first' {
        Mock Invoke-Winget { 1 } -ParameterFilter { $Argument[0] -eq 'list' }
        Mock Invoke-Winget { 0 } -ParameterFilter { $Argument[0] -eq 'install' }
        Install-WingetApp -Entry '9NKSQGP7F2NH::WhatsApp' -Source 'msstore'
        Should -Invoke Invoke-Winget -Times 1 -Exactly -ParameterFilter { $Argument[0] -eq 'install' -and $Argument -contains 'msstore' -and $Argument -notcontains '--scope' }
    }
}

Describe 'Install-ScoopTool' {
    BeforeEach {
        $script:Failed.Clear()
        Mock Invoke-Scoop {}
    }

    It 'skips a tool scoop already has' {
        Mock Test-ScoopApp { $true }
        Install-ScoopTool -Entry 'main/fd'
        Should -Invoke Invoke-Scoop -Times 0 -Exactly
    }

    It 'skips a tool whose command is already on PATH' {
        Mock Test-ScoopApp { $false }
        Mock Test-CommandOnPath { $true } -ParameterFilter { $Name -eq 'rg' }
        Install-ScoopTool -Entry 'main/ripgrep::rg'
        Should -Invoke Invoke-Scoop -Times 0 -Exactly
    }

    It 'installs bucket/name and checks the app folder afterwards' {
        $script:installed = $false
        Mock Test-ScoopApp { $script:installed }
        Mock Test-CommandOnPath { $false }
        Mock Invoke-Scoop { $script:installed = $true }
        Install-ScoopTool -Entry 'main/charm-gum::gum'
        Should -Invoke Invoke-Scoop -Times 1 -Exactly -ParameterFilter { ($Argument -join ' ') -eq 'install main/charm-gum' }
        $script:Failed.Count | Should -Be 0
    }

    It 'records a failure when the app folder never shows up' {
        Mock Test-ScoopApp { $false }
        Mock Test-CommandOnPath { $false }
        Install-ScoopTool -Entry 'dagu/dagu'
        $script:Failed | Should -Be @('scoop dagu/dagu')
    }

    It 'finds an installed app by its "current" folder' {
        $root = Join-Path $TestDrive 'scoop'
        New-Item -ItemType Directory -Path (Join-Path $root 'apps/fd/current') -Force | Out-Null
        Test-ScoopApp -Name 'fd' -Root @($root) | Should -BeTrue
        Test-ScoopApp -Name 'bat' -Root @($root) | Should -BeFalse
    }
}

Describe 'Node, npm and uv output' {
    It "finds fnm's default" {
        Get-FnmDefault -List @('* v18.20.4', '* v20.18.0 default', '* system') | Should -Be '* v20.18.0 default'
        Get-FnmDefault -List @('* system') | Should -BeNullOrEmpty
    }

    It 'reads global package names from npm ls --json' {
        ConvertFrom-NpmList -Json '{"dependencies":{"eslint":{"version":"9.0.0"},"@anthropic-ai/claude-code":{"version":"2.0.0"}}}' |
            Should -Be @('eslint', '@anthropic-ai/claude-code')
        @(ConvertFrom-NpmList -Json 'not json').Count | Should -Be 0
    }

    It 'reads tool names from uv tool list' {
        ConvertFrom-UvToolList -Line @('datasette v0.65.1', '- datasette.exe', 'sherlock-project v0.15.0', '- sherlock.exe') |
            Should -Be @('datasette', 'sherlock-project')
        @(ConvertFrom-UvToolList -Line @('No tools installed')).Count | Should -Be 0
    }
}

Describe 'Check decisions (read-only)' {
    BeforeAll {
        $script:Swag = Join-Path $TestDrive 'swag'
        New-Item -ItemType Directory -Path (Join-Path $script:Swag 'windows') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $script:Swag 'windows/winget') -Value @('Zoom.Zoom::Zoom   # mac: cask/zoom', 'Notion.Notion::Notion   # mac: cask/notion')
        Set-Content -LiteralPath (Join-Path $script:Swag 'windows/scoop') -Value @('main/fd   # mac: brew/fd')
    }

    It 'reports winget as missing instead of failing when it is not installed' {
        Mock Test-Winget { $false }
        Test-WingetList -SwagDir $script:Swag | Should -BeFalse
    }

    It 'reports each missing winget app' {
        Mock Test-Winget { $true }
        Mock Get-WingetInstalledId {
            $ids = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
            [void]$ids.Add('Zoom.Zoom')
            , $ids
        }
        Mock Write-Warn {}
        Test-WingetList -SwagDir $script:Swag | Should -BeFalse
        Should -Invoke Write-Warn -Times 1 -Exactly -ParameterFilter { $Text -eq 'missing: Notion.Notion' }
    }

    It 'passes when everything is there' {
        Mock Test-Winget { $true }
        Mock Get-WingetInstalledId { , (New-Object 'System.Collections.Generic.HashSet[string]') }
        Test-WingetList -SwagDir $script:Swag -AppName @('Zoom Workplace', 'Notion') | Should -BeTrue
    }

    It 'reports scoop as missing instead of failing when it is not installed' {
        Mock Test-Scoop { $false }
        Test-ScoopList -SwagDir $script:Swag | Should -BeFalse
    }

    It 'never installs anything while checking' {
        Mock Invoke-Winget { 0 }
        Mock Invoke-Scoop {}
        Mock Test-Winget { $true }
        Mock Test-Scoop { $true }
        Mock Get-WingetInstalledId { , (New-Object 'System.Collections.Generic.HashSet[string]') }
        $null = Test-WingetList -SwagDir $script:Swag
        $null = Test-StoreList -SwagDir $script:Swag
        $null = Test-ScoopList -SwagDir $script:Swag
        Should -Invoke Invoke-Scoop -Times 0 -Exactly
        Should -Invoke Invoke-Winget -Times 0 -Exactly -ParameterFilter { $Argument[0] -eq 'install' -or $Argument -contains '--accept-source-agreements' }
    }
}

Describe 'Config links' {
    BeforeEach {
        $script:Dir = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $script:Dir | Out-Null
        $script:Src = Join-Path $script:Dir 'sparta.toml'
        $script:Dst = Join-Path $script:Dir 'home/.config/tool.toml'
        Set-Content -LiteralPath $script:Src -Value 'from sparta'
        $script:Record = @{}
        $script:Conflict = @{ All = $null }
    }

    Context 'Get-LinkState' {
        It 'tells a missing file, a link to sparta and a link elsewhere apart' {
            Get-LinkState -Source $script:Src -Destination $script:Dst | Should -Be 'Missing'
            New-Item -ItemType Directory -Path (Split-Path -Parent $script:Dst) -Force | Out-Null
            New-Item -ItemType SymbolicLink -Path $script:Dst -Target $script:Src | Out-Null
            Get-LinkState -Source $script:Src -Destination $script:Dst | Should -Be 'Linked'
            Get-LinkState -Source (Join-Path $script:Dir 'other.toml') -Destination $script:Dst | Should -Be 'Foreign'
        }

        It 'tells sparta copies (fresh, stale) from your own files' {
            New-Item -ItemType Directory -Path (Split-Path -Parent $script:Dst) -Force | Out-Null
            Copy-Item -LiteralPath $script:Src -Destination $script:Dst
            Get-LinkState -Source $script:Src -Destination $script:Dst | Should -Be 'Foreign'

            $script:Record[$script:Dst] = (Get-FileHash -LiteralPath $script:Dst -Algorithm SHA256).Hash
            Get-LinkState -Source $script:Src -Destination $script:Dst -CopyRecord $script:Record | Should -Be 'Copy'

            Set-Content -LiteralPath $script:Src -Value 'sparta changed'
            Get-LinkState -Source $script:Src -Destination $script:Dst -CopyRecord $script:Record | Should -Be 'StaleCopy'

            Set-Content -LiteralPath $script:Dst -Value 'you edited the copy'
            Get-LinkState -Source $script:Src -Destination $script:Dst -CopyRecord $script:Record | Should -Be 'Foreign'
        }
    }

    Context 'Install-SpartaLink' {
        It 'links a missing file, then skips it on the next run' {
            Install-SpartaLink -Source $script:Src -Destination $script:Dst -Conflict $script:Conflict -CopyRecord $script:Record | Should -BeTrue
            Get-LinkState -Source $script:Src -Destination $script:Dst | Should -Be 'Linked'
            Install-SpartaLink -Source $script:Src -Destination $script:Dst -Conflict $script:Conflict -CopyRecord $script:Record | Should -BeFalse
        }

        It 'backs up your file on [b], keeping its content' {
            Mock Read-Answer { 'b' }
            New-Item -ItemType Directory -Path (Split-Path -Parent $script:Dst) -Force | Out-Null
            Set-Content -LiteralPath $script:Dst -Value 'mine'
            Install-SpartaLink -Source $script:Src -Destination $script:Dst -Conflict $script:Conflict -CopyRecord $script:Record | Should -BeTrue
            Get-Content -LiteralPath "$($script:Dst).backup" | Should -Be 'mine'
            Get-LinkState -Source $script:Src -Destination $script:Dst | Should -Be 'Linked'
            $script:Conflict.All | Should -BeNullOrEmpty
        }

        It 'replaces your file on [o] without a backup' {
            Mock Read-Answer { 'o' }
            New-Item -ItemType Directory -Path (Split-Path -Parent $script:Dst) -Force | Out-Null
            Set-Content -LiteralPath $script:Dst -Value 'mine'
            $null = Install-SpartaLink -Source $script:Src -Destination $script:Dst -Conflict $script:Conflict -CopyRecord $script:Record
            Get-LinkState -Source $script:Src -Destination $script:Dst | Should -Be 'Linked'
            Test-Path -LiteralPath "$($script:Dst).backup" | Should -BeFalse
        }

        It 'keeps your file on [s] and asks again until the answer is one of the six' {
            $script:Answers = [System.Collections.Generic.Queue[string]]::new([string[]]@('x', '', 's'))
            Mock Read-Answer { $script:Answers.Dequeue() }
            New-Item -ItemType Directory -Path (Split-Path -Parent $script:Dst) -Force | Out-Null
            Set-Content -LiteralPath $script:Dst -Value 'mine'
            Install-SpartaLink -Source $script:Src -Destination $script:Dst -Conflict $script:Conflict -CopyRecord $script:Record | Should -BeFalse
            Get-Content -LiteralPath $script:Dst | Should -Be 'mine'
            Should -Invoke Read-Answer -Times 3 -Exactly
        }

        It 'remembers a capital answer for every later conflict' {
            Mock Read-Answer { 'S' }
            $other = Join-Path $script:Dir 'home/.config/other.toml'
            New-Item -ItemType Directory -Path (Split-Path -Parent $script:Dst) -Force | Out-Null
            Set-Content -LiteralPath $script:Dst -Value 'mine'
            Set-Content -LiteralPath $other -Value 'mine too'
            $null = Install-SpartaLink -Source $script:Src -Destination $script:Dst -Conflict $script:Conflict -CopyRecord $script:Record
            $null = Install-SpartaLink -Source $script:Src -Destination $other -Conflict $script:Conflict -CopyRecord $script:Record
            Should -Invoke Read-Answer -Times 1 -Exactly
            $script:Conflict.All | Should -Be 'skip'
            Get-Content -LiteralPath $other | Should -Be 'mine too'
        }

        It 'never asks when -OnConflict already answered' {
            Mock Read-Answer { throw 'should not ask' }
            $script:Conflict.All = 'backup'
            New-Item -ItemType Directory -Path (Split-Path -Parent $script:Dst) -Force | Out-Null
            Set-Content -LiteralPath $script:Dst -Value 'mine'
            $null = Install-SpartaLink -Source $script:Src -Destination $script:Dst -Conflict $script:Conflict -CopyRecord $script:Record
            Test-Path -LiteralPath "$($script:Dst).backup" | Should -BeTrue
        }

        It 'copies the file and records its hash when symlinks are not allowed' {
            Mock New-Item { Microsoft.PowerShell.Management\New-Item @PesterBoundParameters }
            Mock New-Item { throw 'A required privilege is not held by the client.' } -ParameterFilter { $ItemType -eq 'SymbolicLink' }
            Install-SpartaLink -Source $script:Src -Destination $script:Dst -Conflict $script:Conflict -CopyRecord $script:Record | Should -BeTrue
            (Get-Item -LiteralPath $script:Dst).LinkType | Should -BeNullOrEmpty
            Get-LinkState -Source $script:Src -Destination $script:Dst -CopyRecord $script:Record | Should -Be 'Copy'
        }

        It 'refreshes an untouched stale copy without asking' {
            Mock Read-Answer { throw 'should not ask' }
            Mock New-Item { Microsoft.PowerShell.Management\New-Item @PesterBoundParameters }
            Mock New-Item { throw 'no symlinks' } -ParameterFilter { $ItemType -eq 'SymbolicLink' }
            $null = Install-SpartaLink -Source $script:Src -Destination $script:Dst -Conflict $script:Conflict -CopyRecord $script:Record
            Set-Content -LiteralPath $script:Src -Value 'sparta changed'
            Install-SpartaLink -Source $script:Src -Destination $script:Dst -Conflict $script:Conflict -CopyRecord $script:Record | Should -BeTrue
            Get-Content -LiteralPath $script:Dst | Should -Be 'sparta changed'
        }

        It 'links a folder, and removing an old link never touches what it pointed at' {
            $swag = Join-Path $script:Dir 'swag'
            $old = Join-Path $script:Dir 'old-swag'
            $link = Join-Path $script:Dir 'home/.config/sparta'
            New-Item -ItemType Directory -Path $swag, $old, (Split-Path -Parent $link) -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $old 'keep.txt') -Value 'keep'
            New-Item -ItemType SymbolicLink -Path $link -Target $old | Out-Null
            $script:Conflict.All = 'overwrite'
            Install-SpartaLink -Source $swag -Destination $link -Conflict $script:Conflict -CopyRecord $script:Record -Directory | Should -BeTrue
            Get-LinkState -Source $swag -Destination $link | Should -Be 'Linked'
            Get-Content -LiteralPath (Join-Path $old 'keep.txt') | Should -Be 'keep'
        }
    }

    Context 'Helpers' {
        It 'reads conflict answers case-sensitively' {
            $state = @{ All = $null }
            Resolve-ConflictChoice -Choice 'o' -State $state | Should -Be 'overwrite'
            $state.All | Should -BeNullOrEmpty
            Resolve-ConflictChoice -Choice 'O' -State $state | Should -Be 'overwrite'
            $state.All | Should -Be 'overwrite'
            Resolve-ConflictChoice -Choice 'B' -State $state | Should -Be 'backup'
            Resolve-ConflictChoice -Choice 'yes' -State $state | Should -BeNullOrEmpty
        }

        It 'never reuses a backup name' {
            $file = Join-Path $script:Dir 'f.toml'
            Get-BackupPath -Path $file | Should -Be "$file.backup"
            Set-Content -LiteralPath "$file.backup" -Value 'older backup'
            Get-BackupPath -Path $file -Now ([datetime]'2026-12-07 10:15:00') | Should -Be "$file.backup-20261207-101500"
        }

        It 'saves the copy record only when there is something to save' {
            $path = Join-Path $script:Dir 'copies.json'
            Save-CopyRecord -Record @{} -Path $path
            Test-Path -LiteralPath $path | Should -BeFalse
            Save-CopyRecord -Record @{ 'C:\a' = 'ABC' } -Path $path
            (Read-CopyRecord -Path $path)['C:\a'] | Should -Be 'ABC'
            Set-Content -LiteralPath $path -Value 'not json'
            (Read-CopyRecord -Path $path).Count | Should -Be 0
        }

        It 'finds espanso where espanso looks, in its order' {
            $h = Join-Path $script:Dir 'h'
            $appData = Join-Path $script:Dir 'AppData'
            Get-EspansoDir -HomeDir $h -AppData $appData | Should -Be (Join-Path $h '.config/espanso')
            New-Item -ItemType Directory -Path (Join-Path $appData 'espanso') -Force | Out-Null
            Get-EspansoDir -HomeDir $h -AppData $appData | Should -Be (Join-Path $appData 'espanso')
            New-Item -ItemType Directory -Path (Join-Path $h '.config/espanso') -Force | Out-Null
            Get-EspansoDir -HomeDir $h -AppData $appData | Should -Be (Join-Path $h '.config/espanso')
            New-Item -ItemType Directory -Path (Join-Path $h '.espanso') -Force | Out-Null
            Get-EspansoDir -HomeDir $h -AppData $appData | Should -Be (Join-Path $h '.espanso')
        }

        It 'links only files that exist in swag' {
            $swag = Join-Path $PSScriptRoot '../swag'
            $links = @(Get-SpartaLink -SpartaHome $swag -HomeDir $script:Dir -EspansoDir $script:Dir -TerminalDir $script:Dir)
            $links.Count | Should -Be 6
            foreach ($l in $links) { Test-Path -LiteralPath $l.Source -PathType Leaf | Should -BeTrue -Because $l.Source }
        }
    }
}

Describe 'Profile block' {
    It 'is added once, however often bootstrap.ps1 runs' {
        $profilePath = Join-Path $TestDrive 'Documents/PowerShell/profile.ps1'
        Test-SpartaBlock -Path $profilePath | Should -BeFalse
        Add-SpartaBlock -Path $profilePath -Body 'Write-Output sparta'
        Add-SpartaBlock -Path $profilePath -Body 'Write-Output sparta'
        $text = Get-Content -LiteralPath $profilePath -Raw
        ([regex]::Matches($text, '# >>> sparta >>>')).Count | Should -Be 1
        $text | Should -Match '# <<< sparta <<<'
        Test-SpartaBlock -Path $profilePath | Should -BeTrue
    }

    It 'keeps what was in the profile already' {
        $profilePath = Join-Path $TestDrive 'existing-profile.ps1'
        Set-Content -LiteralPath $profilePath -Value 'Set-Alias k kubectl'
        Add-SpartaBlock -Path $profilePath -Body $script:ProfileBlockBody
        (Get-Content -LiteralPath $profilePath)[0] | Should -Be 'Set-Alias k kubectl'
        Get-Content -LiteralPath $profilePath -Raw | Should -Match ([regex]::Escape('.config/sparta/dotfiles/profile.ps1'))
    }
}

Describe 'Git settings' {
    It 'matches an include written with ~ or with the home folder spelled out' {
        $wanted = '~/.config/sparta/dotfiles/gitconfig'
        Test-GitInclude -Wanted $wanted -Include @('~/.config/sparta/dotfiles/gitconfig') | Should -BeTrue
        Test-GitInclude -Wanted $wanted -Include @("$HOME/.config/sparta/dotfiles/gitconfig") | Should -BeTrue
        Test-GitInclude -Wanted $wanted -Include @('~/.config/sparta/dotfiles/gitconfig.windows', '~/other') | Should -BeFalse
        Test-GitInclude -Wanted $wanted -Include @() | Should -BeFalse
    }

    BeforeEach {
        Mock Add-GitInclude {}
        Mock Write-GitSetting {}
    }

    It 'adds both includes, and asks for name and email only when unset' {
        Mock Test-CommandOnPath { $true }
        Mock Get-GitInclude { @() }
        Mock Read-GitSetting { '' }
        Mock Read-Answer { if ($Prompt -match 'user\.name') { ' Your Name ' } else { '' } }
        Install-GitConfig
        Should -Invoke Add-GitInclude -Times 1 -Exactly -ParameterFilter { $Path -eq '~/.config/sparta/dotfiles/gitconfig' }
        Should -Invoke Add-GitInclude -Times 1 -Exactly -ParameterFilter { $Path -eq '~/.config/sparta/dotfiles/gitconfig.windows' }
        Should -Invoke Read-Answer -Times 2 -Exactly
        Should -Invoke Write-GitSetting -Times 1 -Exactly -ParameterFilter { $Key -eq 'user.name' -and $Value -eq 'Your Name' }
    }

    It "skips sparta's gitconfig until delta is installed (it pages through delta)" {
        Mock Test-CommandOnPath { $Name -ne 'delta' }
        Mock Get-GitInclude { @() }
        Mock Read-GitSetting { 'set' }
        Install-GitConfig
        Should -Invoke Add-GitInclude -Times 1 -Exactly
        Should -Invoke Add-GitInclude -Times 1 -Exactly -ParameterFilter { $Path -like '*gitconfig.windows' }
    }

    It 'changes nothing on a second run' {
        Mock Test-CommandOnPath { $true }
        Mock Get-GitInclude { $script:GitIncludes }
        Mock Read-GitSetting { 'set' }
        Mock Read-Answer { throw 'should not ask' }
        Install-GitConfig
        Should -Invoke Add-GitInclude -Times 0 -Exactly
        Should -Invoke Write-GitSetting -Times 0 -Exactly
    }

}

Describe 'Git settings, with real git' -Skip:(-not (Get-Command -Name git -CommandType Application -ErrorAction SilentlyContinue)) {
    BeforeAll {
        # A throwaway global config, run from outside any repo.
        $script:OldGlobal = $env:GIT_CONFIG_GLOBAL
        $env:GIT_CONFIG_GLOBAL = Join-Path $TestDrive 'gitconfig'
        Push-Location -LiteralPath $TestDrive
    }
    AfterAll {
        Pop-Location
        $env:GIT_CONFIG_GLOBAL = $script:OldGlobal
    }

    It 'writes ~ into the include, not an expanded home folder, and finds it again' {
        Add-GitInclude -Path '~/.config/sparta/dotfiles/gitconfig.windows'
        Get-Content -LiteralPath $env:GIT_CONFIG_GLOBAL -Raw | Should -Match 'path = ~/\.config/sparta/dotfiles/gitconfig\.windows'
        Test-GitInclude -Wanted '~/.config/sparta/dotfiles/gitconfig.windows' -Include @(Get-GitInclude) | Should -BeTrue
    }

    It 'can read gitconfig.windows' {
        $file = Join-Path $PSScriptRoot '../swag/dotfiles/gitconfig.windows'
        & git config --file $file --get core.autocrlf | Should -Be 'false'
        & git config --file $file --get core.longpaths | Should -Be 'true'
    }
}

Describe 'Secrets file' {
    It 'is made once from the template, private, and never overwritten' {
        $template = Join-Path $TestDrive 'secrets.example'
        $secrets = Join-Path $TestDrive '.secrets'
        Set-Content -LiteralPath $template -Value '# export OPENAI_API_KEY=""'
        Install-SecretsFile -Template $template -Path $secrets
        Test-PrivateFile -Path $secrets | Should -BeTrue
        Set-Content -LiteralPath $secrets -Value 'export MY_KEY="kept"'
        Install-SecretsFile -Template $template -Path $secrets
        Get-Content -LiteralPath $secrets | Should -Be 'export MY_KEY="kept"'
    }
}

Describe 'Windows settings' {
    BeforeEach {
        Mock Get-WindowsSetting { [pscustomobject]@{ Name = 'long paths'; Key = 'HKLM:\X'; Value = 'LongPathsEnabled'; Admin = $true } }
        Mock Enable-RegistryFlag {}
    }

    It 'skips a setting that is on already, without asking' {
        Mock Test-RegistryFlag { $true }
        Mock Read-Answer { throw 'should not ask' }
        Install-WindowsSetting
        Should -Invoke Enable-RegistryFlag -Times 0 -Exactly
    }

    It 'changes nothing when you say no' {
        Mock Test-RegistryFlag { $false }
        Mock Read-Answer { 'n' }
        Install-WindowsSetting
        Should -Invoke Enable-RegistryFlag -Times 0 -Exactly
    }

    It 'warns and carries on when the admin prompt is declined' {
        Mock Test-RegistryFlag { $false }
        Mock Read-Answer { '' }
        Mock Enable-RegistryFlag { throw 'The operation was canceled by the user.' }
        Mock Write-Warn {}
        { Install-WindowsSetting } | Should -Not -Throw
        Should -Invoke Write-Warn -Times 1 -Exactly -ParameterFilter { $Text -match 'needs admin rights' }
    }
}

Describe 'Get-WindowsSetting' {
    It 'lists only the three settings from the plan' {
        @(Get-WindowsSetting).Value | Should -Be @('EnableClipboardHistory', 'AllowDevelopmentWithoutDevLicense', 'LongPathsEnabled')
    }
}

Describe 'Windows Terminal fragment' {
    It 'is valid JSON with one PowerShell 7 profile' {
        $json = Get-Content -LiteralPath (Join-Path $PSScriptRoot '../swag/config/windows-terminal/sparta.json') -Raw | ConvertFrom-Json
        @($json.profiles).Count | Should -Be 1
        $json.profiles[0].commandline | Should -Match 'pwsh\.exe'
    }
}
