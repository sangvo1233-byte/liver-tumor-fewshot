[CmdletBinding()]
param(
    [string]$Range,
    [string]$MessageFile,
    [switch]$AllRefs
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modeCount = @(
    [bool]$Range,
    [bool]$MessageFile,
    [bool]$AllRefs
) | Where-Object { $_ } | Measure-Object | Select-Object -ExpandProperty Count
if ($modeCount -gt 1) {
    throw 'Use only one of -Range, -MessageFile, or -AllRefs.'
}

$coAuthorPrefix = 'Co-Authored-' + 'By:'
$anthropicMail = 'noreply@' + 'anthropic' + '\.com'
$generatedPrefix = 'Generated ' + 'with ' + '\[?' + 'Claude' + ' Code'
$patterns = @(
    ($coAuthorPrefix + '.*(?:Claude|anthropic)')
    $anthropicMail
    $generatedPrefix
)

if ($MessageFile) {
    if (-not (Test-Path -LiteralPath $MessageFile -PathType Leaf)) {
        throw "Message file not found: $MessageFile"
    }
    $text = Get-Content -LiteralPath $MessageFile -Raw
    $source = "message file '$MessageFile'"
} else {
    $gitArgs = @('log', '--no-color', '--format=%B')
    if ($AllRefs) {
        $gitArgs += '--all'
        $source = 'all local refs'
    } elseif ($Range) {
        $gitArgs += $Range
        $source = "commit range '$Range'"
    } else {
        $gitArgs += @('-1', 'HEAD')
        $source = 'HEAD'
    }

    $text = (& git @gitArgs)
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to read Git commit messages for $source."
    }
    $text = $text -join [Environment]::NewLine
}

foreach ($pattern in $patterns) {
    if ([regex]::IsMatch($text, $pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
        Write-Error "Commit-message policy check failed for $source."
        exit 1
    }
}

Write-Output "Commit-message policy check passed for $source."
exit 0
