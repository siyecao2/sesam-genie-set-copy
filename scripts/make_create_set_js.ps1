param(
    [Parameter(Mandatory = $true)][string]$SetName,
    [Parameter(Mandatory = $true)][string]$Members,
    [Parameter(Mandatory = $true)][string]$Objects,
    [Parameter(Mandatory = $true)][string]$Out
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $Members)) { throw "Members file not found: $Members" }
if (-not (Test-Path -LiteralPath $Objects)) { throw "Objects file not found: $Objects" }

$memberList = Get-Content -LiteralPath $Members -Encoding ASCII | Where-Object { $_ -ne "" }
$objectSet = New-Object System.Collections.Generic.HashSet[string]
Get-Content -LiteralPath $Objects -Encoding ASCII | Where-Object { $_ -ne "" } | ForEach-Object { [void]$objectSet.Add($_) }

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("// Create set $SetName (members copied from source model, missing names skipped)")
[void]$sb.AppendLine("$SetName = Set();")
$missing = New-Object System.Collections.Generic.List[string]
$added = 0
foreach ($m in $memberList) {
    if ($objectSet.Contains($m)) {
        [void]$sb.AppendLine("$SetName.add($m);")
        $added++
    }
    else {
        $missing.Add($m)
    }
}
[void]$sb.AppendLine("$SetName.name = `"$SetName`";")
[void]$sb.AppendLine("print(`"SET_CREATED members=$added`");")

[System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.Encoding]::ASCII)

Write-Output "SET=$SetName SOURCE=$($memberList.Count) ADDED=$added MISSING=$($missing.Count) OUT=$Out"
if ($missing.Count -gt 0) {
    Write-Output ("MISSING_NAMES=" + ($missing -join ","))
}
