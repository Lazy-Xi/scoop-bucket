param([switch]$EimOnly, [switch]$NanoOnly)
$ErrorActionPreference = 'Stop'
$apps = @{
    'espflash' = 'esp-rs/espflash'
    'cargo-espflash' = 'esp-rs/espflash'
    'esp-generate' = 'esp-rs/esp-generate'
    'espup' = 'esp-rs/espup'
    'cargo-generate' = 'cargo-generate/cargo-generate'
    'nano' = 'chawyehsu/nano-for-windows'
    'picotool' = 'raspberrypi/pico-sdk-tools'
    'argus' = 'Ray-lea/Argus'
    'hivecast' = 'Lazy-Xi/HiveCast'
    'srun' = 'zu1k/srun'
    'eim' = 'espressif/idf-im-ui'
}
function Set-EimHooks($manifest) {
    $manifest.env_add_path = '.'
    $manifest.bin = ,@('eim-active.exe', 'eim', '--esp-idf-json-path "$persist_dir\tools"')
    $manifest.pre_install = 'Copy-Item -LiteralPath "$dir\eim-cli.exe" -Destination "$dir\eim-active.exe" -Force'
    $manifest.post_install = @(
        '$repair = Join-Path $scoopdir "buckets\$bucket\bin\repair-eim.ps1"'
        '$shell = Join-Path $env:ProgramFiles "PowerShell\7\pwsh.exe"'
        'if ((Test-Path -LiteralPath $repair) -and (Test-Path -LiteralPath $shell) -and (Test-Path "$persist_dir\tools\eim_idf.json")) {'
        '    & $shell -NoLogo -NoProfile -File $repair -AppDir $dir -DataDir $persist_dir -Release $version'
        '    if ($LASTEXITCODE) { Write-Warning "Local EIM fix not applied. Using the upstream CLI." }'
        '}'
    )
}
if ($EimOnly -and $NanoOnly) { throw "Select only one app" }
if ($EimOnly) { $apps = @{ eim = $apps.eim } }
if ($NanoOnly) { $apps = @{ nano = $apps.nano } }
$cache = @{}
foreach ($name in $apps.Keys) {
    $repo = $apps[$name]
    if (!$cache[$repo]) {
        $cache[$repo] = gh api "repos/$repo/releases/latest" | ConvertFrom-Json
        if ($LASTEXITCODE) { throw "Release lookup failed for $repo" }
    }
    $release = $cache[$repo]
    $tag = $release.tag_name
    $prefix = if ($name -eq 'srun') { '' } else { 'v' }
    $format = if ($name -eq 'nano') { '(\d+\.\d+)' } else { '(\d+\.\d+\.\d+)' }
    if ($tag -notmatch ('^' + $prefix + $format + '(-\d+)?$')) { throw "Unexpected tag $tag" }
    $base = $Matches[1]
    $version = $tag.Substring($prefix.Length)
    $pattern = switch ($name) {
        'eim' { 'eim-cli-windows-x64.exe' }
        'srun' { "srun-$version.x86_64-pc-windows-msvc.zip" }
        'nano' { "nano-$version-win-64.zip" }
        'picotool' { "picotool-$base-x64-win.zip" }
        'argus' { "Argus_${version}_x64.exe" }
        'hivecast' { "HiveCast-$tag+*-Windows-x64.zip" }
        'cargo-generate' { "$name-$tag-x86_64-pc-windows-msvc.tar.gz" }
        default { "$name-x86_64-pc-windows-msvc.zip" }
    }
    $assets = @($release.assets | Where-Object name -Like $pattern)
    if ($assets.Count -ne 1) { throw "Missing or ambiguous asset for $name" }
    $asset = $assets[0]
    $url = $asset.browser_download_url
    if (!$url.StartsWith("https://github.com/$repo/releases/download/$tag/")) { throw $url }
    $path = "bucket/$name.json"
    if (Test-Path $path) {
        $old = Get-Content $path -Raw | ConvertFrom-Json
        if ($old.version -eq $version) {
            if ("sha256:$($old.architecture.'64bit'.hash)" -ne $asset.digest) { throw "Changed release for $name" }
            if ($name -eq 'eim') {
                $current = Get-Content $path -Raw | ConvertFrom-Json -AsHashtable
                Set-EimHooks $current
                $current | ConvertTo-Json -Depth 6 | Set-Content $path -Encoding utf8NoBOM
            }
            Write-Host "$name $version verified"
            continue
        }
        if ([version]($version.Replace('-', '.')) -lt [version]($old.version.Replace('-', '.'))) { throw "Downgrade for $name" }
    }
    $file = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
    try {
        Invoke-WebRequest $url -OutFile $file
        $hash = (Get-FileHash $file -Algorithm SHA256).Hash.ToLowerInvariant()
        if ("sha256:$hash" -ne $asset.digest) { throw "Digest mismatch for $name" }
        if ($name -eq 'argus') {
            $manifest = Get-Content $path -Raw | ConvertFrom-Json
            $manifest.version = $version
            $manifest.architecture.'64bit'.url = $url + '#/Argus.exe'
            $manifest.architecture.'64bit'.hash = $hash
            $manifest | ConvertTo-Json -Depth 6 | Set-Content $path -Encoding utf8NoBOM
            continue
        }
        if ($name -eq 'eim') {
            $url += '#/eim-cli.exe'
            $exe = 'eim-cli.exe'
        } else {
            $entries = @(tar -tf $file | Where-Object { $_ -match "(^|/)$name\.exe$" })
            if ($LASTEXITCODE -or $entries.Count -ne 1) { throw "Check archive layout for $name" }
            $exe = $entries[0] -replace '^\./',''
            if ($exe -notmatch '^[a-zA-Z0-9_./+-]+$' -or $exe.Contains('..') -or $exe.StartsWith('/')) { throw $exe }
        }
        Write-Host "$name $version $exe"
        $manifest = [ordered]@{
            version = $version
            homepage = if ($name -eq 'picotool') { 'https://github.com/raspberrypi/picotool' } else { "https://github.com/$repo" }
            license = switch ($name) {
                'nano' { 'GPL-3.0-or-later' }
                'picotool' { 'BSD-3-Clause' }
                'hivecast' { 'Unknown' }
                'srun' { 'GPL-3.0' }
                default { 'Apache-2.0' }
            }
            architecture = @{ '64bit' = [ordered]@{ url = $url; hash = $hash } }
        }
        if ($name -eq 'hivecast') { $manifest.shortcuts = ,@($exe, 'HiveCast') }
        elseif ($name -eq 'eim') {
            # EIM adds its directory to PATH. Keep the binary distinct from the configured shim.
            Set-EimHooks $manifest
        }
        else { $manifest.bin = $exe }
        $manifest | ConvertTo-Json -Depth 6 | Set-Content $path -Encoding utf8NoBOM
    } finally {
        if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
    }
}

# Refresh both package tables from the same manifests.
$rows = foreach ($item in Get-ChildItem bucket/*.json | Sort-Object Name) {
    $pkg = Get-Content $item.FullName -Raw | ConvertFrom-Json
    $assets = $pkg.architecture.'64bit'
    $hashes = @($assets.hash)
    if (!$hashes.Count -or $hashes.Count -ne @($assets.url).Count -or ($hashes -cnotmatch '^[0-9a-f]{64}$')) {
        throw "Invalid SHA-256 for $item"
    }
    $sha = $hashes -join '`<br>`'
    '| [`{0}`](bucket/{0}.json) | `{1}` | `{2}` |' -f $item.BaseName, $pkg.version, $sha
}
foreach ($doc in 'README.md','README.en.md') {
    $header = if ($doc -eq 'README.md') { '| 名称 | 版本 | 哈希（SHA-256） |' } else { '| Name | Version | Hash (SHA-256) |' }
    $content = Get-Content $doc -Raw
    $pattern = '(?s)<!-- packages:start -->.*?<!-- packages:end -->'
    if ([regex]::Matches($content, $pattern).Count -ne 1) { throw "Check table markers in $doc" }
    $table = @('<!-- packages:start -->', $header, '| --- | --- | --- |') + $rows + '<!-- packages:end -->'
    $updated = $content -replace $pattern, ($table -join [Environment]::NewLine)
    if ($content -cne $updated) { Set-Content $doc $updated -NoNewline -Encoding utf8NoBOM }
}
