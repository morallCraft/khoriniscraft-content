param(
    [Parameter(Mandatory=$true)][string]$ModsFolder,
    [Parameter(Mandatory=$true)][string]$Version
)
$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw 'Use a version like 1.0.0 (without v).' }
$source = (Resolve-Path -LiteralPath $ModsFolder).Path
$mods = @(Get-ChildItem -LiteralPath $source -File -Filter '*.jar' | Sort-Object Name)
if ($mods.Count -eq 0) { throw 'No JAR files in the selected folder.' }
$tag = "v$Version"
$out = Join-Path $PSScriptRoot "release-$tag"
if (Test-Path -LiteralPath $out) { throw "Output folder already exists: $out. Rename it before retrying." }
$names = @{}
$entries = @(foreach ($mod in $mods) {
    $name = $mod.Name -replace '[^A-Za-z0-9_.-]', '-'
    if ($name -notmatch '^[A-Za-z0-9][A-Za-z0-9_.-]*\.jar$') { throw "Invalid filename: $name" }
    if ($names.ContainsKey($name)) { throw "Duplicate release filename: $name" }
    $names[$name] = $mod.FullName
    if ($mod.Length -ge 2GB) { throw "Release asset is too large: $name" }
    [ordered]@{
        path = "mods/$name"
        sha256 = (Get-FileHash -LiteralPath $mod.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        url = "https://github.com/morallCraft/khoriniscraft-content/releases/download/$tag/$name"
    }
})
New-Item -ItemType Directory -Path $out | Out-Null
foreach ($entry in $entries) {
    $name = $entry.path.Substring(5)
    $target = Join-Path $out $name
    Copy-Item -LiteralPath $names[$name] -Destination $target
    if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne $entry.sha256) { throw "File changed during copying: $name" }
}
$manifest = [ordered]@{
    modpackVersion = $Version
    minecraftVersion = '26.3'
    neoForgeVersion = '26.3.0.119'
    files = $entries
}
$json = ConvertTo-Json -InputObject $manifest -Depth 6
[IO.File]::WriteAllText((Join-Path $out 'manifest.json'), $json, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Release prepared: $out"
Write-Host "Create a GitHub Release with tag $tag and upload ALL files from that folder."
