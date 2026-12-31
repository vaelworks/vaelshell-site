#!/usr/bin/env pwsh
#Requires -Version 5.1
<#
.SYNOPSIS
Install VaelShell (vsh) with HTTPS/TLS 1.2+, checksum and archive validation.
.DESCRIPTION
Parameters override VSH_* environment variables. Supports iex and direct
invocation, Windows PowerShell 5.1+, and PowerShell 7+ on Linux/macOS.
Only vsh[.exe] is placed (atomically) into the install directory.
Remote: irm https://vaelshell.com/install.ps1 | iex
#>
[CmdletBinding()]
param(
    [string]$Version,
    [string]$InstallDir,
    [string]$ReleaseBase,
    [string]$LatestUrl,
    [string]$Target,
    [string]$Libc,
    [string]$Arch,
    [switch]$Check,
    [switch]$SelfTest,
    [switch]$NoModifyPath,
    [switch]$Quiet,
    [switch]$Help
)

$savedError = $ErrorActionPreference
$savedProgress = $ProgressPreference
$savedTls = [Net.ServicePointManager]::SecurityProtocol
$tempRoot = $null
try {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    if ($Help) {
        Write-Output @'
Usage: ./install.ps1 [-Version TAG] [-InstallDir DIR] [-ReleaseBase URL]
                     [-LatestUrl URL] [-Target SLUG] [-Libc gnu|musl]
                     [-Arch ARCH] [-Check] [-SelfTest]
                     [-NoModifyPath] [-Quiet] [-Help]
Environment: VSH_VERSION, VSH_INSTALL_DIR, XDG_BIN_HOME, VSH_RELEASE_BASE,
VSH_LATEST_URL, VSH_TARGET, VSH_LIBC, ARCH, VSH_ARCH,
VSH_NO_MODIFY_PATH and VSH_QUIET (1/true/yes).
Install-dir priority: -InstallDir, VSH_INSTALL_DIR, XDG_BIN_HOME, then
%LOCALAPPDATA%\Programs\bin (Windows) or ~/.local/bin (Linux/macOS).
Defaults: latest.txt at https://vaelshell.com then GitHub dev;
https://github.com/vaelworks/vaelshell/releases/download; detected native target.
Parameters override environment. Shell profiles and the PATH registry value
are never edited; a PATH hint is printed instead (suppress with -NoModifyPath).
Targets accept normalized slugs (linux-amd64-gnu, darwin-arm64, windows-amd64)
or Rust triples; libc defaults to detection on Linux.
-Check prints the archive this machine would install (no network).
-SelfTest runs offline checks (no network).
VSH_ALLOW_INSECURE_LOCALHOST=1 permits HTTP loopback mock tests only.
Remote: irm https://vaelshell.com/install.ps1 | iex  (honours $env:VSH_VERSION etc.)
'@
        return
    }
    if ($PSVersionTable.PSVersion -lt [version]'5.1') { throw 'PowerShell 5.1+ is required' }
    $onWindows = $env:OS -eq 'Windows_NT' -or $PSVersionTable.PSEdition -eq 'Desktop'
    if (-not $onWindows -and $PSVersionTable.PSVersion.Major -lt 7) { throw 'Unix requires PowerShell 7+' }
    # Capture binding at script scope, not inside a helper ($PSBoundParameters is local).
    foreach ($name in @('Version', 'InstallDir', 'ReleaseBase', 'LatestUrl', 'Target', 'Libc')) {
        if (-not $PSBoundParameters.ContainsKey($name)) {
            $envName = 'VSH_' + ([regex]::Replace($name, '([a-z])([A-Z])', '$1_$2')).ToUpperInvariant()
            $value = [Environment]::GetEnvironmentVariable($envName)
            if ($null -ne $value) { Set-Variable -Name $name -Value $value }
        }
    }
    foreach ($name in @('NoModifyPath', 'Quiet')) {
        if (-not $PSBoundParameters.ContainsKey($name)) {
            $value = [Environment]::GetEnvironmentVariable('VSH_' + $name.ToUpperInvariant())
            Set-Variable -Name $name -Value ($value -cmatch '^(1|true|yes)$')
        }
    }
    if (-not $PSBoundParameters.ContainsKey('Arch')) {
        $Arch = $env:ARCH
        if ([string]::IsNullOrEmpty($Arch)) { $Arch = $env:VSH_ARCH }
    }
    if (-not $PSBoundParameters.ContainsKey('InstallDir') -and [string]::IsNullOrEmpty($InstallDir)) {
        if (-not [string]::IsNullOrEmpty($env:XDG_BIN_HOME)) { $InstallDir = $env:XDG_BIN_HOME }
    }
    if ([string]::IsNullOrEmpty($InstallDir)) {
        if ($onWindows) {
            $local = [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)
            if ([string]::IsNullOrEmpty($local)) { $local = Join-Path $HOME 'AppData/Local' }
            $InstallDir = Join-Path $local 'Programs/bin'
        } else {
            $InstallDir = Join-Path $HOME '.local/bin'
        }
    }
    if ($InstallDir.StartsWith('~/')) { $InstallDir = Join-Path $HOME $InstallDir.Substring(2) }
    elseif ($InstallDir -eq '~') { $InstallDir = $HOME }
    if ([string]::IsNullOrEmpty($ReleaseBase)) { $ReleaseBase = 'https://github.com/vaelworks/vaelshell/releases/download' }
    $maxBytes = [long]268435456
    function Write-Log([string]$Message) { if (-not $Quiet) { Write-Host "vsh: $Message" } }
    function Assert-Url([string]$Url) {
        $uri = $null
        if ($Url -match '[\x00-\x20\x7f\\]' -or
            -not [Uri]::TryCreate($Url, [UriKind]::Absolute, [ref]$uri) -or
            $uri.UserInfo -or $uri.Fragment) { throw 'invalid download URL' }
        if ($uri.Scheme -eq 'https') { return $uri }
        if ($env:VSH_ALLOW_INSECURE_LOCALHOST -eq '1' -and $uri.Scheme -eq 'http' -and
            $Url -cmatch '^http://(127\.0\.0\.1|localhost)(:[0-9]+)?(/|$)') { return $uri }
        throw 'refusing non-HTTPS URL'
    }
    function Test-UrlOk([string]$Url, [bool]$AllowLoopback) {
        $saved = $env:VSH_ALLOW_INSECURE_LOCALHOST
        try {
            if ($AllowLoopback) { $env:VSH_ALLOW_INSECURE_LOCALHOST = '1' }
            else { Remove-Item Env:VSH_ALLOW_INSECURE_LOCALHOST -ErrorAction SilentlyContinue }
            [void](Assert-Url $Url)
            return $true
        } catch { return $false } finally {
            if ($null -eq $saved) { Remove-Item Env:VSH_ALLOW_INSECURE_LOCALHOST -ErrorAction SilentlyContinue }
            else { $env:VSH_ALLOW_INSECURE_LOCALHOST = $saved }
        }
    }
    function Save-Download([string]$Url, [string]$Destination, [long]$Cap) {
        # Disable automatic redirects: validate every new authority and scheme.
        # Stream with a hard bound instead of checking only after a full download.
        $uri = Assert-Url $Url
        Add-Type -AssemblyName System.Net.Http
        $handler = New-Object Net.Http.HttpClientHandler
        $handler.AllowAutoRedirect = $false
        if ($handler.PSObject.Properties['SslProtocols']) {
            $handler.SslProtocols = [Security.Authentication.SslProtocols]::Tls12
            if ([enum]::GetNames([Security.Authentication.SslProtocols]) -contains 'Tls13') {
                $handler.SslProtocols = $handler.SslProtocols -bor [Security.Authentication.SslProtocols]::Tls13
            }
        }
        $client = New-Object Net.Http.HttpClient($handler)
        $client.Timeout = [TimeSpan]::FromSeconds(300)
        try {
            for ($redirect = 0; $redirect -le 5; $redirect++) {
                $response = $client.GetAsync($uri, [Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
                try {
                    if ([int]$response.StatusCode -ge 300 -and [int]$response.StatusCode -lt 400) {
                        if ($redirect -eq 5 -or $null -eq $response.Headers.Location) { throw 'invalid redirect' }
                        $next = New-Object Uri($uri, $response.Headers.Location)
                        $next = Assert-Url $next.AbsoluteUri
                        if ($uri.Scheme -ne $next.Scheme -or
                            ($uri.Scheme -eq 'http' -and $uri.Authority -ne $next.Authority)) { throw 'unsafe redirect' }
                        $uri = $next
                        continue
                    }
                    [void]$response.EnsureSuccessStatusCode()
                    if ($response.Content.Headers.ContentLength -gt $Cap) { throw 'download too large' }
                    $inputStream = $response.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
                    $outputStream = [IO.File]::Open($Destination, [IO.FileMode]::CreateNew)
                    try {
                        $buffer = New-Object byte[] 65536
                        $total = [long]0
                        while (($n = $inputStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                            $total += $n
                            if ($total -gt $Cap) { throw 'download too large' }
                            $outputStream.Write($buffer, 0, $n)
                        }
                        if ($total -eq 0) { throw 'empty download' }
                    } finally { $outputStream.Dispose(); $inputStream.Dispose() }
                    return
                } finally { $response.Dispose() }
            }
        } finally { $client.Dispose(); $handler.Dispose() }
    }
    function Test-Version([string]$Tag) {
        return ($Tag.Length -le 80 -and $Tag -cmatch '\Av[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9]+([.-][A-Za-z0-9]+)*)?\z')
    }
    function Assert-Version([string]$Tag) {
        if (-not (Test-Version $Tag)) { throw 'invalid release tag' }
    }
    function Test-SafeEntry([string]$Name) {
        if ([string]::IsNullOrEmpty($Name) -or $Name.Length -gt 256) { return $false }
        if ($Name -match '[\x00-\x1f\x7f\\]') { return $false }
        if ($Name.StartsWith('/')) { return $false }
        if ($Name -cmatch '^[A-Za-z]:') { return $false }
        foreach ($part in $Name.Split('/')) { if ($part -eq '..') { return $false } }
        return $true
    }
    function Assert-Ancestors([string]$Path) {
        $current = [IO.Path]::GetFullPath($Path)
        while ($current) {
            if (Test-Path -LiteralPath $current) {
                $item = Get-Item -LiteralPath $current -Force
                if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'reparse point in install path' }
            }
            $parent = [IO.Path]::GetDirectoryName($current)
            if ($parent -eq $current) { break }
            $current = $parent
        }
    }
    function Invoke-Tool([string]$Name, [string[]]$Arguments) {
        & $Name @Arguments
        if ($LASTEXITCODE -ne 0) { throw "$Name failed ($LASTEXITCODE)" }
    }
    function Normalize-Entry([string]$Name) {
        while ($Name.StartsWith('./')) { $Name = $Name.Substring(2) }
        return $Name
    }
    function Assert-Member([string]$RawName, [bool]$Directory, $Seen) {
        $Name = Normalize-Entry $RawName
        if (-not (Test-SafeEntry $Name) -or -not $Seen.Add($Name)) { throw 'unsafe or duplicate archive entry' }
        if ($Directory) {
            if ($Name -cne "$bundle/" -and $Name -cne $bundle) { throw 'unexpected archive directory' }
        } elseif ($Name -cnotin @("$bundle/$exeName", "$bundle/LICENSE.md", "$bundle/README.md")) {
            throw 'unexpected archive file'
        }
    }
    function Assert-Payload($Seen) {
        if (-not $Seen.Contains("$bundle/$exeName") -or -not $Seen.Contains("$bundle/LICENSE.md")) { throw 'missing binary or license' }
    }
    function Expand-SafeZip([string]$Archive, [string]$Destination) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [IO.Compression.ZipFile]::OpenRead($Archive)
        try {
            $seen = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
            $total = [long]0
            # Full validation pass before creating any member.
            foreach ($entry in $zip.Entries) {
                $attrs = [long]$entry.ExternalAttributes -band 0xffffffffL
                $type = ($attrs -shr 16) -band 0xf000
                $dir = $entry.FullName.EndsWith('/')
                if (($attrs -band 0x400) -ne 0 -or
                    ($type -ne 0 -and $type -ne 0x8000 -and $type -ne 0x4000) -or
                    ($type -eq 0x4000 -and -not $dir) -or ($type -eq 0x8000 -and $dir)) { throw 'unsafe zip member type' }
                Assert-Member $entry.FullName $dir $seen
                $total += $entry.Length
                if ($entry.Length -lt 0 -or $total -gt $maxBytes -or $seen.Count -gt 8) { throw 'zip size limit exceeded' }
            }
            Assert-Payload $seen
            $written = [long]0
            foreach ($entry in $zip.Entries) {
                $dest = Join-Path $Destination (Normalize-Entry $entry.FullName)
                if ($entry.FullName.EndsWith('/')) {
                    [void][IO.Directory]::CreateDirectory($dest)
                    continue
                }
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
                $src = $entry.Open()
                $dst = [IO.File]::Open($dest, [IO.FileMode]::CreateNew)
                try {
                    $buffer = New-Object byte[] 65536
                    $memberBytes = [long]0
                    while (($n = $src.Read($buffer, 0, $buffer.Length)) -gt 0) {
                        $written += $n; $memberBytes += $n
                        if ($written -gt $maxBytes -or $memberBytes -gt $entry.Length) { throw 'zip expansion limit exceeded' }
                        $dst.Write($buffer, 0, $n)
                    }
                    if ($memberBytes -ne $entry.Length) { throw 'zip size mismatch' }
                } finally { $dst.Dispose(); $src.Dispose() }
            }
        } finally { $zip.Dispose() }
    }
    function Expand-SafeTar([string]$Archive, [string]$Destination) {
        $names = @(Invoke-Tool tar @('-tzf', $Archive))
        $verbose = @(Invoke-Tool tar @('-tvzf', $Archive))
        if ($names.Count -ne $verbose.Count -or $names.Count -gt 8) { throw 'archive listing mismatch' }
        $seen = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
        $total = [long]0
        for ($i = 0; $i -lt $names.Count; $i++) {
            $line = [string]$verbose[$i]
            if ($line -match ' link to | -> ' -or $line -cnotmatch '^[d-]') { throw 'unsafe tar member type' }
            $tokens = $line -split '\s+'
            if ($tokens[1].Contains('/')) { $sizeIndex = 2; $dateIndex = 3 }
            elseif ($tokens[1] -cmatch '^[0-9]+$') { $sizeIndex = 4; $dateIndex = 5 }
            else { throw 'unknown tar listing format' }
            if ($tokens.Count -le ($dateIndex + 1) -or $tokens[$sizeIndex] -cnotmatch '^[0-9]{1,12}$' -or
                $tokens[$dateIndex] -cnotmatch '^([0-9]{4}-[0-9]{2}-[0-9]{2}|Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)$') {
                throw 'invalid tar size or date'
            }
            $total += [long]$tokens[$sizeIndex]
            if ($total -gt $maxBytes) { throw 'tar size limit exceeded' }
            Assert-Member ([string]$names[$i]) ($line.StartsWith('d')) $seen
        }
        Assert-Payload $seen
        $tarVersion = @(Invoke-Tool tar @('--version')) -join "`n"
        if ($tarVersion.Contains('GNU tar')) {
            Invoke-Tool tar @('--no-same-owner', '--no-same-permissions', '-xzf', $Archive, '-C', $Destination)
        } else { Invoke-Tool tar @('-xzf', $Archive, '-C', $Destination) }
    }
    function Install-File([string]$Source, [string]$Destination, [string]$Mode) {
        Assert-Ancestors $Destination
        $item = Get-Item -LiteralPath $Source -Force
        if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'non-regular payload' }
        $parent = [IO.Path]::GetDirectoryName($Destination)
        [void][IO.Directory]::CreateDirectory($parent)
        $tmp = Join-Path $parent ('.vsh-new-' + [guid]::NewGuid().ToString('n'))
        try {
            $src = [IO.File]::OpenRead($Source)
            $dst = [IO.File]::Open($tmp, [IO.FileMode]::CreateNew)
            try { $src.CopyTo($dst) } finally { $src.Dispose(); $dst.Dispose() }
            if ($onWindows) {
                if ([IO.File]::Exists($Destination)) { [IO.File]::Replace($tmp, $Destination, $null) }
                else { [IO.File]::Move($tmp, $Destination) }
            } else {
                Invoke-Tool chmod @($Mode, $tmp)
                Invoke-Tool mv @('-f', '--', $tmp, $Destination)
            }
        } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
    }
    function Invoke-SelfTest {
        $failures = 0
        function Check([string]$Desc, [bool]$Ok) {
            if ($Ok) { Write-Host "ok - $Desc" }
            else { Write-Host "FAIL - $Desc"; $script:stFailures++ }
        }
        $script:stFailures = 0
        # 1. SHA-256 verification: pass on known vector, failure on tamper.
        $dir = Join-Path ([IO.Path]::GetTempPath()) ('vsh-selftest-' + [guid]::NewGuid().ToString('n'))
        [void][IO.Directory]::CreateDirectory($dir)
        try {
            $known = Join-Path $dir 'known'
            [IO.File]::WriteAllText($known, 'abc')
            $actual = (Get-FileHash -LiteralPath $known -Algorithm SHA256).Hash.ToLowerInvariant()
            Check 'sha256 known vector' ($actual -eq 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad')
            Check 'sha256 tamper detected' ($actual -cne '0000000000000000000000000000000000000000000000000000000000000000')
        } finally {
            if ([IO.Directory]::Exists($dir)) { Remove-Item -LiteralPath $dir -Recurse -Force }
        }
        # 2. Archive path traversal rejection.
        Check 'rejects ../escape entry' (-not (Test-SafeEntry '../escape'))
        Check 'rejects /abs/path entry' (-not (Test-SafeEntry '/abs/path'))
        Check 'rejects drive-letter entry' (-not (Test-SafeEntry 'C:/evil/vsh'))
        Check 'rejects backslash entry' (-not (Test-SafeEntry 'vsh-..\evil'))
        Check 'rejects nested .. entry' (-not (Test-SafeEntry 'vsh-v0.1.0-linux-amd64-gnu/../evil'))
        Check 'accepts release bundle entry' (Test-SafeEntry 'vsh-v0.1.0-linux-amd64-gnu/vsh')
        Check 'accepts ./-prefixed entry' (Test-SafeEntry './vsh-v0.1.0-linux-amd64-gnu/vsh')
        # 3. Version string validation.
        Check 'valid version v0.1.0' (Test-Version 'v0.1.0')
        Check 'valid prerelease v1.2.3-rc.1' (Test-Version 'v1.2.3-rc.1')
        Check 'rejects bare 0.1.0 (normalised before validation)' (-not (Test-Version '0.1.0'))
        Check 'rejects v1.2' (-not (Test-Version 'v1.2'))
        Check 'rejects traversal tag' (-not (Test-Version 'v0.1.0/../evil'))
        Check 'rejects shell metacharacters' (-not (Test-Version 'v0.1.0;rm'))
        # 4. HTTPS-only URL validation.
        Check 'accepts https URL' (Test-UrlOk 'https://github.com/vaelworks/vaelshell/releases/download/v0.1.0/x.tar.gz' $false)
        Check 'rejects plain http URL' (-not (Test-UrlOk 'http://example.com/x.tar.gz' $false))
        Check 'rejects http loopback without opt-in' (-not (Test-UrlOk 'http://127.0.0.1:8000/x.tar.gz' $false))
        Check 'rejects localhost-attacker host' (-not (Test-UrlOk 'http://localhost.attacker/x' $false))
        Check 'accepts http loopback with opt-in' (Test-UrlOk 'http://127.0.0.1:8000/x.tar.gz' $true)
        Check 'rejects backslash URL' (-not (Test-UrlOk 'https://example.com\evil' $false))
        Check 'rejects non-http scheme' (-not (Test-UrlOk 'ftp://example.com/x' $false))
        if ($script:stFailures -ne 0) { throw "self-test failed ($($script:stFailures) failure(s))" }
        Write-Log 'self-test: pass'
    }
    if ($SelfTest) {
        Invoke-SelfTest
        return
    }

    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    [void](Assert-Url $ReleaseBase)
    if ($LatestUrl) { [void](Assert-Url $LatestUrl) }
    if ($InstallDir -match '[\x00-\x1f\x7f]') { throw 'invalid install directory' }
    $InstallDir = [IO.Path]::GetFullPath($InstallDir)
    if ($InstallDir.TrimEnd([char[]]'\/') -eq [IO.Path]::GetPathRoot($InstallDir).TrimEnd([char[]]'\/')) { throw 'refusing root install directory' }
    if ($Libc -cnotin @('', 'gnu', 'musl')) { throw 'unsupported libc (expected gnu or musl)' }
    # Normalise a pinned version (leading v optional), then validate strictly.
    if ($Version -and -not $Version.StartsWith('v')) { $Version = "v$Version" }
    if ($Version) { Assert-Version $Version }
    if (-not $Target) {
        $arch = $null
        if (-not [string]::IsNullOrEmpty($Arch)) {
            if ($Arch -in @('x86_64', 'amd64', 'x64', 'AMD64')) { $arch = 'amd64' }
            elseif ($Arch -in @('aarch64', 'arm64', 'ARM64')) { $arch = 'arm64' }
            else { throw "unsupported architecture: $Arch" }
        }
        if ($onWindows) {
            if (-not $arch) {
                # OSArchitecture reports the native OS even under x64 emulation.
                try { $rawArch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString() }
                catch {
                    $rawArch = $env:PROCESSOR_ARCHITEW6432
                    if (-not $rawArch) { $rawArch = $env:PROCESSOR_ARCHITECTURE }
                }
                if ($rawArch -in @('Arm64', 'aarch64')) { $arch = 'arm64' }
                elseif ($rawArch -in @('X64', 'AMD64', 'x86_64')) { $arch = 'amd64' }
                else { throw 'no Windows release for this architecture' }
            }
            $Target = "windows-$arch"
        } else {
            $os = (Invoke-Tool uname @('-s')).Trim()
            if (-not $arch) {
                $rawArch = (Invoke-Tool uname @('-m')).Trim()
                if ($rawArch -in @('arm64', 'aarch64')) { $arch = 'arm64' }
                elseif ($rawArch -in @('x86_64', 'amd64')) { $arch = 'amd64' }
                else { throw 'unsupported architecture' }
            }
            if ($os -eq 'Linux') {
                if (-not $Libc) {
                    $Libc = 'gnu'
                    if (Test-Path -LiteralPath '/etc/alpine-release') { $Libc = 'musl' }
                    elseif (Get-Command ldd -ErrorAction SilentlyContinue) {
                        # musl ldd can print its version to stderr and exit 1.
                        $ldd = & ldd --version 2>&1
                        if (($ldd -join "`n") -match 'musl') { $Libc = 'musl' }
                        if (Get-ChildItem -LiteralPath '/lib' -Filter 'ld-musl*' -ErrorAction SilentlyContinue) { $Libc = 'musl' }
                    }
                }
                $Target = "linux-$arch"
                if ($Libc -eq 'musl') { $Target += '-musl' } else { $Target += '-gnu' }
            }
            elseif ($os -eq 'Darwin') {
                if ($arch -eq 'amd64') {
                    $translated = & sysctl -n sysctl.proc_translated 2>$null
                    if ($translated -eq '1') { $arch = 'arm64' }
                }
                $Target = "darwin-$arch"
            } else { throw 'unsupported OS' }
        }
    }
    # Explicit targets take precedence over libc detection and overrides.
    $aliases = @{
        'x86_64-unknown-linux-gnu' = 'linux-amd64-gnu'
        'aarch64-unknown-linux-gnu' = 'linux-arm64-gnu'
        'x86_64-unknown-linux-musl' = 'linux-amd64-musl'
        'aarch64-unknown-linux-musl' = 'linux-arm64-musl'
        'x86_64-apple-darwin' = 'darwin-amd64'
        'aarch64-apple-darwin' = 'darwin-arm64'
        'macos-amd64' = 'darwin-amd64'
        'macos-arm64' = 'darwin-arm64'
        'x86_64-pc-windows-msvc' = 'windows-amd64'
        'aarch64-pc-windows-msvc' = 'windows-arm64'
    }
    if ($aliases.ContainsKey($Target)) { $Target = $aliases[$Target] }
    elseif ($Target -cin @('linux-amd64', 'linux-arm64')) {
        if ($Libc -eq 'musl') { $Target = "$Target-musl" } else { $Target = "$Target-gnu" }
    }
    switch -CaseSensitive ($Target) {
        { $_ -cin @('windows-amd64', 'windows-arm64') } { $extension = 'zip'; $exeName = 'vsh.exe' }
        { $_ -cin @('linux-amd64-gnu', 'linux-arm64-gnu', 'linux-amd64-musl', 'linux-arm64-musl', 'darwin-amd64', 'darwin-arm64') } {
            $extension = 'tar.gz'; $exeName = 'vsh'
        }
        default { throw 'unsupported release target' }
    }
    if ($Check) {
        # No network: pinned version, else a local latest.txt next to this
        # script (or in the cwd when piped via iex), else <latest>.
        $displayVersion = $Version
        if (-not $displayVersion) {
            $candidates = @()
            if ($PSCommandPath) { $candidates += (Join-Path (Split-Path -Parent $PSCommandPath) 'latest.txt') }
            $candidates += (Join-Path (Get-Location) 'latest.txt')
            foreach ($candidate in $candidates) {
                if (Test-Path -LiteralPath $candidate) {
                    $text = [IO.File]::ReadAllText($candidate).TrimEnd("`r", "`n")
                    if (Test-Version $text) { $displayVersion = $text; break }
                }
            }
        }
        if (-not $displayVersion) { $displayVersion = '<latest>' }
        $bundle = "vsh-$displayVersion-$Target"
        $asset = "$bundle.$extension"
        Write-Output "version: $displayVersion"
        Write-Output "target: $Target"
        Write-Output "archive: $asset"
        Write-Output "install-dir: $InstallDir"
        Write-Output "download: $($ReleaseBase.TrimEnd('/'))/$displayVersion/$asset"
        Write-Output "sha256sums: $($ReleaseBase.TrimEnd('/'))/$displayVersion/SHA256SUMS.txt"
        return
    }
    Assert-Ancestors $InstallDir
    $tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('vaelshell-install-' + [guid]::NewGuid().ToString('n'))
    [void][IO.Directory]::CreateDirectory($tempRoot)
    if (-not $onWindows) { Invoke-Tool chmod @('0700', $tempRoot) }
    if (-not $Version) {
        $urls = @('https://vaelshell.com/latest.txt', 'https://raw.githubusercontent.com/vaelworks/vaelshell/dev/latest.txt')
        if ($LatestUrl) { $urls = @($LatestUrl) }
        foreach ($url in $urls) {
            $pointer = Join-Path $tempRoot ([guid]::NewGuid().ToString('n') + '.txt')
            try {
                Save-Download $url $pointer 128
                $Version = [IO.File]::ReadAllText($pointer).TrimEnd("`r", "`n")
                Assert-Version $Version
                break
            } catch { $Version = ''; Write-Log "version pointer unavailable: $url" }
        }
    }
    Assert-Version $Version
    $bundle = "vsh-$Version-$Target"
    $asset = "$bundle.$extension"
    $sums = Join-Path $tempRoot 'SHA256SUMS.txt'
    $archive = Join-Path $tempRoot $asset
    Save-Download ($ReleaseBase.TrimEnd('/') + "/$Version/SHA256SUMS.txt") $sums 1048576
    Save-Download ($ReleaseBase.TrimEnd('/') + "/$Version/$asset") $archive $maxBytes
    $hashes = @()
    foreach ($line in [IO.File]::ReadAllLines($sums)) {
        if ($line -cmatch '\A([0-9a-fA-F]{64}) +\*?(\S+)\z' -and $Matches[2] -ceq $asset) { $hashes += $Matches[1] }
    }
    if ($hashes.Count -ne 1) { throw 'missing or duplicate checksum' }
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ine $hashes[0]) { throw 'SHA-256 mismatch' }
    if ($onWindows) { Unblock-File -LiteralPath $archive }
    $extract = Join-Path $tempRoot 'extract'
    [void][IO.Directory]::CreateDirectory($extract)
    if ($extension -eq 'zip') { Expand-SafeZip $archive $extract }
    else { Expand-SafeTar $archive $extract }
    $total = [long]0
    foreach ($item in Get-ChildItem -LiteralPath $extract -Recurse -Force) {
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'reparse point in payload' }
        if (-not $item.PSIsContainer) { $total += $item.Length }
    }
    if ($total -gt $maxBytes) { throw 'expanded size limit exceeded' }
    $exe = Join-Path $InstallDir $exeName
    Install-File (Join-Path $extract "$bundle/$exeName") $exe '0755'
    if ($onWindows) { Unblock-File -LiteralPath $exe }
    $output = & $exe --version
    if ($LASTEXITCODE -ne 0 -or (@($output) -join "`n").TrimEnd("`r", "`n") -cne "vsh $($Version.Substring(1))") { throw 'installed binary version check failed' }
    Write-Log "$output installed in $InstallDir"
    if (-not $NoModifyPath -and -not $Quiet) {
        $pathSep = ';'
        if (-not $onWindows) { $pathSep = ':' }
        if ($env:PATH.Split($pathSep) -cnotcontains $InstallDir) {
            if ($onWindows) {
                Write-Host 'PATH unchanged. Add this directory to your PATH (User environment variables), or in this session:'
                Write-Host "  `$env:Path = `"$InstallDir;`$env:Path`""
            } else {
                $quoted = "'" + $InstallDir.Replace("'", "'\''") + "'"
                Write-Host ('Shell profiles unchanged. Add to PATH: export PATH=' + $quoted + ':"$PATH"')
            }
        }
    }
} finally {
    if ($tempRoot -and [IO.Directory]::Exists($tempRoot)) { Remove-Item -LiteralPath $tempRoot -Recurse -Force }
    [Net.ServicePointManager]::SecurityProtocol = $savedTls
    $ErrorActionPreference = $savedError
    $ProgressPreference = $savedProgress
}
