$ErrorActionPreference = 'Stop'
$apps = @{
    'espflash' = 'esp-rs/espflash'
    'cargo-espflash' = 'esp-rs/espflash'
    'esp-generate' = 'esp-rs/esp-generate'
    'espup' = 'esp-rs/espup'
    'cargo-generate' = 'cargo-generate/cargo-generate'
    'picotool' = 'raspberrypi/pico-sdk-tools'
    'hivecast' = 'Lazy-Xi/HiveCast'
    'srun' = 'zu1k/srun'
}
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
    if ($tag -notmatch ('^' + $prefix + '(\d+\.\d+\.\d+)(-\d+)?$')) { throw "Unexpected tag $tag" }
    $base = $Matches[1]
    $version = $tag.Substring($prefix.Length)
    $pattern = switch ($name) {
        'srun' { "srun-$version.x86_64-pc-windows-msvc.zip" }
        'picotool' { "picotool-$base-x64-win.zip" }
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
        $entries = @(tar -tf $file | Where-Object { $_ -match "(^|/)$name\.exe$" })
        if ($LASTEXITCODE -or $entries.Count -ne 1) { throw "Check archive layout for $name" }
        $exe = $entries[0] -replace '^\./',''
        if ($exe -notmatch '^[a-zA-Z0-9_./+-]+$' -or $exe.Contains('..') -or $exe.StartsWith('/')) { throw $exe }
        Write-Host "$name $version $exe"
        $manifest = [ordered]@{
            version = $version
            homepage = if ($name -eq 'picotool') { 'https://github.com/raspberrypi/picotool' } else { "https://github.com/$repo" }
            license = switch ($name) {
                'picotool' { 'BSD-3-Clause' }
                'hivecast' { 'Unknown' }
                'srun' { 'GPL-3.0' }
                default { 'Apache-2.0' }
            }
            architecture = @{ '64bit' = [ordered]@{ url = $url; hash = $hash } }
        }
        if ($name -eq 'hivecast') { $manifest.shortcuts = ,@($exe, 'HiveCast') }
        else { $manifest.bin = $exe }
        $manifest | ConvertTo-Json -Depth 6 | Set-Content $path -Encoding utf8NoBOM
    } finally {
        if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
    }
}

# Refresh both package tables from the same manifests.
$rows = foreach ($item in Get-ChildItem bucket/*.json | Sort-Object Name) {
    $pkg = Get-Content $item.FullName -Raw | ConvertFrom-Json
    $sha = $pkg.architecture.'64bit'.hash
    if ($sha -notmatch '^[0-9a-f]{64}$') { throw "Invalid SHA-256 for $item" }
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
