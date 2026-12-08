param(
    [Parameter(Mandatory = $true)][string]$Gnx,
    [ValidateSet("plate", "beam")][string]$Kind = "plate",
    [string]$Out
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression.FileSystem

if (-not (Test-Path -LiteralPath $Gnx)) { throw "GNX not found: $Gnx" }

$tmp = [System.IO.Path]::Combine([System.IO.Path]::GetTempPath(), "gnx_obj_" + [guid]::NewGuid().ToString("N") + ".xml")
$zip = [System.IO.Compression.ZipFile]::OpenRead($Gnx)
try {
    $entry = $zip.Entries | Where-Object { $_.FullName -eq "modelData.xml" } | Select-Object -First 1
    if ($null -eq $entry) { throw "modelData.xml not found inside $Gnx" }
    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $tmp, $true)
}
finally {
    $zip.Dispose()
}

if ($Kind -eq "plate") {
    $pattern = '<(flat_plate|curved_shell) name="([^"]+)"'
}
else {
    $pattern = '<(straight_beam|curved_beam) name="([^"]+)"'
}

$names = New-Object System.Collections.Generic.HashSet[string]
$reader = [System.IO.StreamReader]::new($tmp, [System.Text.Encoding]::ASCII)
try {
    while (($line = $reader.ReadLine()) -ne $null) {
        if ($line -match $pattern) { [void]$names.Add($Matches[2]) }
    }
}
finally {
    $reader.Close()
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
}

$sorted = $names | Sort-Object

if ($Out) {
    [System.IO.File]::WriteAllLines($Out, $sorted, [System.Text.Encoding]::ASCII)
    Write-Output "KIND=$Kind OBJECTS=$($names.Count) OUT=$Out"
}
else {
    $sorted
}
