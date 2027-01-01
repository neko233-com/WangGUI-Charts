#Requires -Version 7.3
# Publish only source and metadata from a clean, immutable version tag.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Push-Location (Split-Path $PSScriptRoot)
try {
    if (git status --porcelain) { throw 'Commit or remove local changes before packaging.' }
    $manifest = Get-Content wang.toml -Raw
    $name = [regex]::Match($manifest, '(?m)^name = "(WangGUI-[A-Za-z0-9-]+)"').Groups[1].Value
    $version = [regex]::Match($manifest, '(?m)^version = "(\d+\.\d+\.\d+)"').Groups[1].Value
    if (!$name -or !$version) { throw 'Expected a WangGUI package with a stable version' }
    $tag = "v$version"
    if ((git rev-parse HEAD) -ne (git rev-parse "$tag^{commit}")) { throw 'HEAD is not the release commit' }
    $files = @(git ls-tree -r --name-only $tag -- LICENSE README.md wang.toml dependencies.json src)
    if ($files.Count -lt 5 -or ($files | Where-Object {$_ -notmatch '^(LICENSE|README\.md|wang\.toml|dependencies\.json|src/[a-zA-Z0-9._-]+\.wang)$'})) {
        throw 'Unexpected file in source archive'
    }
    New-Item -ItemType Directory -Path dist -Force | Out-Null
    $archive = "dist/$name-$tag.zip"
    git archive --format=zip "--prefix=$name/" "--output=$archive" $tag -- @files
    $zip = [IO.Compression.ZipFile]::OpenRead((Resolve-Path $archive))
    try {
        $entries = @($zip.Entries | Where-Object Name | ForEach-Object FullName)
        $expected = @($files | ForEach-Object { "$name/$_" })
        if (Compare-Object -ReferenceObject $expected -DifferenceObject $entries -CaseSensitive) { throw 'Archive entries differ from release source' }
    } finally { $zip.Dispose() }
    Get-FileHash -Algorithm SHA256 $archive
} finally { Pop-Location }
