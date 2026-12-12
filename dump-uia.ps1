# Read-only UIA dump of the already-running DP-DESKTOP-04R Release window.
#
# Attaches as an accessibility client (which is what makes AccessKit publish),
# walks the ControlView tree and writes a text tree plus a JSON summary. It does
# not launch, click, type, focus or change any state: it is a read assertion, not
# an input driver. Navigation for this evidence was performed with
# InvokePattern against the already-running process; the dump itself stays
# read-only.
#
# Usage:
#   pwsh -NoProfile -File dump-uia.ps1 -ProcessId <pid> -OutDir <dir> -Label <label>
param(
    [Parameter(Mandatory = $true)][int]$ProcessId,
    [Parameter(Mandatory = $true)][string]$OutDir,
    [string]$Label = 'window'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

function Dump-Tree($root, [int]$maxDepth = 8) {
    $lines = New-Object System.Collections.Generic.List[string]
    $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
    $stack = New-Object System.Collections.Generic.Stack[object]
    $stack.Push(@($root, 0))
    while ($stack.Count -gt 0) {
        $item = $stack.Pop()
        $el = $item[0]; $depth = $item[1]
        if ($depth -gt $maxDepth) { continue }
        $ct = $el.Current.ControlType.ProgrammaticName -replace 'ControlType.', ''
        $name = $el.Current.Name
        $aid = $el.Current.AutomationId
        $rect = $el.Current.BoundingRectangle
        $patterns = @()
        foreach ($p in @(
            [System.Windows.Automation.InvokePattern]::Pattern,
            [System.Windows.Automation.SelectionItemPattern]::Pattern,
            [System.Windows.Automation.TogglePattern]::Pattern,
            [System.Windows.Automation.ScrollPattern]::Pattern,
            [System.Windows.Automation.TextPattern]::Pattern)) {
            $supported = $false
            try { $supported = $el.TryGetCurrentPattern($p, [ref]$null) } catch { }
            if ($supported) { $patterns += ($p.ProgrammaticName -replace 'PatternIdentifiers.Pattern$','Pattern') }
        }
        $pad = '  ' * $depth
        $lines.Add(("{0}{1} | name='{2}' | id='{3}' | rect={4},{5},{6},{7} | enabled={8} | {9}" -f `
            $pad, $ct, $name, $aid, `
            [int]$rect.X, [int]$rect.Y, [int]$rect.Width, [int]$rect.Height, `
            $el.Current.IsEnabled, ($patterns -join ',')))
        $child = $walker.GetFirstChild($el)
        while ($child -ne $null) {
            $stack.Push(@($child, $depth + 1))
            $child = $walker.GetNextSibling($child)
        }
    }
    return $lines
}

$proc = Get-Process -Id $ProcessId
if ($proc.MainWindowHandle -eq 0) { throw "no main window for pid $ProcessId" }
$root = [System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$proc.MainWindowHandle)
# AccessKit publishes after an AT client attaches; let one frame pass.
Start-Sleep -Milliseconds 2500
$lines = Dump-Tree $root
$lines | Set-Content -Path (Join-Path $OutDir "uia-$Label-tree.txt") -Encoding utf8

$kinds = @{}
foreach ($line in $lines) {
    $ct = ($line -split '\|')[0].Trim()
    if ($kinds.ContainsKey($ct)) { $kinds[$ct]++ } else { $kinds[$ct] = 1 }
}
$named = @($lines | Where-Object { $_ -match "name='[^']+'" })
$invokable = @($lines | Where-Object { $_ -match 'InvokePattern' })
$legacy = @($lines | Where-Object { $_ -match 'Legacy cohort 1–531' })
$post = @($lines | Where-Object { $_ -match 'Post-Gate cohort 532–571' })
$target = @($lines | Where-Object { $_ -match '目标窗口' -and $_ -match 'btc-updown-5m-' })
$range = @($lines | Where-Object { $_ -match '300 秒' })
$source = @($lines | Where-Object { $_ -match 'Shadow 账本第 532 行' })
[ordered]@{
    label               = $Label
    pid                 = $ProcessId
    window_name         = $root.Current.Name
    nodes               = $lines.Count
    named_nodes         = $named.Count
    invokable_nodes     = $invokable.Count
    control_types       = $kinds
    key_checks          = [ordered]@{
        cohort_legacy       = $legacy.Count -gt 0
        cohort_post         = $post.Count -gt 0
        research_target     = $target.Count -gt 0
        research_range      = $range.Count -gt 0
        research_source     = $source.Count -gt 0
        research_scope      = ($target.Count -gt 0 -and $range.Count -gt 0 -and $source.Count -gt 0)
        open_in_replay      = @($lines | Where-Object { $_ -match "name='Open in Replay'" }).Count -gt 0
        analyze_in_research = @($lines | Where-Object { $_ -match "name='Analyze in Research'" }).Count -gt 0
    }
    matched_names       = [ordered]@{
        cohort_legacy   = @($legacy | ForEach-Object { ($_ -split "name='")[1] -replace "'.*$", '' })
        cohort_post     = @($post | ForEach-Object { ($_ -split "name='")[1] -replace "'.*$", '' })
        research_target = @($target | ForEach-Object { ($_ -split "name='")[1] -replace "'.*$", '' })
        research_range  = @($range | ForEach-Object { ($_ -split "name='")[1] -replace "'.*$", '' })
        research_source = @($source | ForEach-Object { ($_ -split "name='")[1] -replace "'.*$", '' })
    }
} | ConvertTo-Json -Depth 6 | Set-Content -Path (Join-Path $OutDir "uia-$Label-summary.json") -Encoding utf8

"nodes=$($lines.Count) named=$($named.Count) invokable=$($invokable.Count) cohort_legacy=$($legacy.Count -gt 0) cohort_post=$($post.Count -gt 0) research_scope=$($target.Count -gt 0 -and $range.Count -gt 0 -and $source.Count -gt 0)"
