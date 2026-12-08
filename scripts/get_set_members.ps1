param(
    [Parameter(Mandatory = $true)][string]$Gnx,
    [Parameter(Mandatory = $true)][string]$SetName,
    [string]$Out
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression.FileSystem

if (-not (Test-Path -LiteralPath $Gnx)) { throw "GNX not found: $Gnx" }

$tmp = [System.IO.Path]::Combine([System.IO.Path]::GetTempPath(), "gnx_set_" + [guid]::NewGuid().ToString("N") + ".xml")
$zip = [System.IO.Compression.ZipFile]::OpenRead($Gnx)
try {
    $entry = $zip.Entries | Where-Object { $_.FullName -eq "modelData.xml" } | Select-Object -First 1
    if ($null -eq $entry) { throw "modelData.xml not found inside $Gnx" }
    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $tmp, $true)
}
finally {
    $zip.Dispose()
}

$members = New-Object System.Collections.Generic.List[string]
$reader = [System.IO.StreamReader]::new($tmp, [System.Text.Encoding]::ASCII)
try {
    $inSet = $false
    $found = $false
    $pattern = '<set name="' + [regex]::Escape($SetName) + '">'
    while (($line = $reader.ReadLine()) -ne $null) {
        if (-not $inSet) {
            if ($line -match $pattern) { $inSet = $true; $found = $true }
            continue
        }
        if ($line -match '</set>') { break }
        if ($line -match '<concept concept_ref="([^"]+)"') { $members.Add($Matches[1]) }
    }
}
finally {
    $reader.Close()
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
}

if (-not $found) { throw "Set not found in modelData.xml: $SetName" }

if ($Out) {
    [System.IO.File]::WriteAllLines($Out, $members, [System.Text.Encoding]::ASCII)
    Write-Output "SET=$SetName MEMBERS=$($members.Count) OUT=$Out"
}
else {
    $members
}
