# PSScriptAnalyzer settings for sparta's PowerShell files. From the repo root:
#   Invoke-ScriptAnalyzer -Path . -Recurse -Settings ./tests/PSScriptAnalyzerSettings.psd1
@{
    Severity     = @('Error', 'Warning')

    ExcludeRules = @(
        # bootstrap.ps1, twirl.ps1 and the profile are console screens: coloured
        # text for a person to read is the point, like slay's printf. Nothing
        # pipes their output.
        'PSAvoidUsingWriteHost'
    )

    Rules        = @{
        # Windows PowerShell 5.1 starts bootstrap.ps1 and must parse it (and
        # twirl.ps1) before it can re-launch it in PowerShell 7.
        PSUseCompatibleSyntax = @{
            Enable         = $true
            TargetVersions = @('5.1', '7.0')
        }
    }
}
