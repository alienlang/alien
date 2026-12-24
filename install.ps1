# Alien toolchain installer for 64-bit Windows (Windows PowerShell 5.1 or PowerShell 7).
# Windows packages are not published yet. Keep the entry point disabled until native validation.
# Usage: powershell -ExecutionPolicy Bypass -File install.ps1 [-NoModifyPath]
# $env:ALIEN_VERSION selects latest (default) or a tag such as v0.1.0 or v0.2.0-rc.1.
# $env:ALIEN_INSTALL selects the install root (default %USERPROFILE%\.alien).
# Failures throw instead of calling exit, which would close an interactive session.
param([switch]$NoModifyPath)

function Install-Alien([bool]$ModifyPath) {
    Set-StrictMode -Version 2.0
    $ErrorActionPreference = 'Stop'
    $asset = 'alien-windows-x86_64.zip'
    $tools = 'alien', 'alien-run', 'alien-compiler', 'alien-fmt'
    $tagPattern = '\Av(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-rc\.(0|[1-9][0-9]*))?\z'

    # Follow redirects by hand so that every hop must be HTTPS.
    function Save-Url([string]$Url, [string]$Path) {
        $uri = [Uri]$Url
        for ($hop = 0; $hop -lt 10; $hop++) {
            if ($uri.Scheme -cne 'https') { throw "alien-install: refusing non-HTTPS URL $uri" }
            $request = [Net.HttpWebRequest][Net.WebRequest]::Create($uri)
            $request.AllowAutoRedirect = $false
            $request.UserAgent = 'alien-install'
            $request.Timeout = 30000
            try { $response = $request.GetResponse() }
            catch { throw "alien-install: download failed: $Url ($($_.Exception.Message))" }
            try {
                $status = [int]$response.StatusCode
                if ($status -ge 300 -and $status -lt 400 -and $response.Headers['Location']) {
                    $uri = New-Object Uri($uri, $response.Headers['Location'])
                    continue
                }
                if ($status -ne 200) { throw "alien-install: download failed: $Url (HTTP $status)" }
                $file = [IO.File]::Create($Path)
                try { $response.GetResponseStream().CopyTo($file) } finally { $file.Dispose() }
                return
            } finally { $response.Dispose() }
        }
        throw "alien-install: too many redirects: $Url"
    }

    function Test-Checksum([string]$Name, [string]$Dir) {
        $entries = @([IO.File]::ReadAllLines("$Dir\SHA256SUMS.txt") | Where-Object { ($_ -split '\s+\*?', 2)[-1] -ceq $Name })
        if ($entries.Count -ne 1 -or $entries[0] -cnotmatch '\A[0-9a-f]{64} [ *]') {
            throw "alien-install: SHA256SUMS.txt must list $Name exactly once"
        }
        $got = (Get-FileHash -LiteralPath "$Dir\$Name" -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($got -cne $entries[0].Substring(0, 64)) {
            throw "alien-install: checksum mismatch for $Name; if a release was just published, retry"
        }
    }

    # Check every entry before extraction, then return the packaged tag.
    function Expand-Package([string]$Zip, [string]$Dir, [string]$Version) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [IO.Compression.ZipFile]::OpenRead($Zip)
        try {
            foreach ($entry in $archive.Entries) {
                $kind = ($entry.ExternalAttributes -shr 16) -band 0xF000
                if ($entry.FullName -cnotmatch '\Aalien/[^\\:]*\z' -or $entry.FullName -match '(^|/)\.\.?(/|$)' -or
                    $kind -notin 0, 0x4000, 0x8000) { throw "alien-install: unsafe archive entry $($entry.FullName)" }
            }
        } finally { $archive.Dispose() }
        [IO.Compression.ZipFile]::ExtractToDirectory($Zip, $Dir)
        $files = @($tools | ForEach-Object { "bin\$_.exe" }) + 'VERSION', 'README.md', 'LICENSE-APACHE', 'LICENSE-MIT'
        foreach ($name in $files) {
            if (-not [IO.File]::Exists("$Dir\alien\$name")) { throw "alien-install: archive lacks $name" }
        }
        if (-not [IO.Directory]::Exists("$Dir\alien\lib")) { throw 'alien-install: archive lacks lib' }
        $tag = [IO.File]::ReadAllText("$Dir\alien\VERSION") -replace '\r?\n\z', ''
        if ($tag -cnotmatch $tagPattern) { throw 'alien-install: archive has an invalid VERSION' }
        if ($Version -cne 'latest' -and $Version -cne $tag) { throw "alien-install: requested $Version but got $tag" }
        return $tag
    }

    function Test-Toolchain([string]$Bin, [string]$Tag) {
        $output = & "$Bin\alien.exe" --version
        if ($LASTEXITCODE -ne 0 -or "$output" -cne "alien $Tag") { throw "alien-install: $Tag failed its smoke test" }
        $null = & "$Bin\alien-run.exe" --help
        if ($LASTEXITCODE -ne 0) { throw "alien-install: $Tag failed its smoke test" }
    }

    # True for a junction made by this installer, false when nothing exists. Anything else belongs to the user.
    function Test-Link([string]$Path) {
        try { $attributes = [int][IO.File]::GetAttributes($Path) }
        catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] { return $false }
        if ($attributes -band 0x400) {
            $link = [string]@((Get-Item -LiteralPath $Path -Force).Target)[0]
            $prefix = "$root\toolchains\"
            if ($link.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and
                $link.Substring($prefix.Length) -cmatch '\A(v[0-9.]+(?:-rc\.[0-9]+)?)\.[a-f0-9]{8}\z' -and
                $Matches[1] -cmatch $tagPattern) { return $true }
        }
        throw "alien-install: refusing to replace existing $Path"
    }

    # Windows cannot replace a junction in one step: keep the old one as current.old until the new one works.
    # A run interrupted between the two renames is repaired by the next run.
    function Switch-Current([string]$Root, [string]$Target, [string]$Tag) {
        $current = "$Root\current"; $old = "$Root\current.old"; $new = "$Root\current.new"
        if (Test-Link $new) { [IO.Directory]::Delete($new) }
        $null = New-Item -ItemType Junction -Path $new -Target $Target
        $hadOld = Test-Link $current
        $switched = $false
        try {
            if ($hadOld) { [IO.Directory]::Move($current, $old) }
            [IO.Directory]::Move($new, $current)
            $switched = $true
            Test-Toolchain "$current\bin" $Tag
        } catch {
            if ($switched) { [IO.Directory]::Delete($current) }
            if (Test-Link $old) { [IO.Directory]::Move($old, $current) }
            if (Test-Link $new) { [IO.Directory]::Delete($new) }
            throw
        }
        if ($hadOld) { [IO.Directory]::Delete($old) }
    }

    # Edit the raw registry value so that entries such as %USERPROFILE%\bin stay unexpanded.
    function Add-UserPath([string]$Bin) {
        $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
        try {
            $path = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            $parts = @($path -split ';' | ForEach-Object { [Environment]::ExpandEnvironmentVariables($_).TrimEnd('\') })
            if ($parts -notcontains $Bin) {
                $kind = [Microsoft.Win32.RegistryValueKind]::ExpandString
                if ($key.GetValueNames() -contains 'Path') { $kind = $key.GetValueKind('Path') }
                $key.SetValue('Path', "$Bin;$path".TrimEnd(';'), $kind)
                # Tell running programs (WM_SETTINGCHANGE) so that new terminals see the change.
                $signature = '[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr ' +
                    'SendMessageTimeout(IntPtr w, uint m, UIntPtr p, string l, uint f, uint t, out UIntPtr r);'
                $user32 = Add-Type -MemberDefinition $signature -Name User32 -Namespace AlienInstall -PassThru
                $result = [UIntPtr]::Zero
                $null = $user32::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, 'Environment', 2, 5000, [ref]$result)
                Write-Host "alien-install: added $Bin to the user PATH"
            }
        } finally { $key.Dispose() }
        if (($env:Path -split ';') -notcontains $Bin) { $env:Path = "$Bin;$env:Path" }
    }

    if ($env:OS -cne 'Windows_NT') { throw 'alien-install: use install.sh on Linux and macOS' }
    $arch = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    if ($arch -cne 'AMD64') { throw "alien-install: no prebuilt package for Windows $arch" }
    $version = if ($env:ALIEN_VERSION) { $env:ALIEN_VERSION } else { 'latest' }
    if ($version -cne 'latest' -and $version -cnotmatch $tagPattern) {
        throw 'alien-install: ALIEN_VERSION must be latest, vX.Y.Z or vX.Y.Z-rc.N'
    }
    $root = if ($env:ALIEN_INSTALL) { $env:ALIEN_INSTALL } else { "$env:USERPROFILE\.alien" }
    if ($root -notmatch '\A[A-Za-z]:[\\/]+[^\\/]' -or $root -match '[;%\[\]*?"<>|\x00-\x1f]') {
        throw 'alien-install: the install root must be an absolute drive path without ; % or wildcards'
    }
    $root = [IO.Path]::GetFullPath($root).TrimEnd('\')
    $base = 'https://github.com/alienlang/alien/releases/latest/download'
    if ($version -cne 'latest') { $base = "https://github.com/alienlang/alien/releases/download/$version" }

    $toolchains = [IO.Directory]::CreateDirectory("$root\toolchains")
    if ([int]$toolchains.Attributes -band 0x400) { throw "alien-install: refusing to use linked $root\toolchains" }
    # The open handle is the lock, so Windows releases it even if this process is killed.
    try { $lock = New-Object IO.FileStream("$root\.install.lock", 'CreateNew', 'ReadWrite', 'None', 1, [IO.FileOptions]::DeleteOnClose) }
    catch { throw "alien-install: another install is using $root ($($_.Exception.Message))" }
    $id = [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $stage = "$root\toolchains\.stage.$id"
    $target = $null; $done = $false
    $protocol = [Net.ServicePointManager]::SecurityProtocol
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $hasCurrent = Test-Link "$root\current"
        $null = Test-Link "$root\current.new"
        if (Test-Link "$root\current.old") {
            if ($hasCurrent) { [IO.Directory]::Delete("$root\current.old") }
            else { [IO.Directory]::Move("$root\current.old", "$root\current") }
        }
        $null = [IO.Directory]::CreateDirectory($stage)
        Write-Host "alien-install: downloading $version for windows-x86_64"
        Save-Url "$base/SHA256SUMS.txt" "$stage\SHA256SUMS.txt"
        Save-Url "$base/$asset" "$stage\$asset"
        Test-Checksum $asset $stage
        $tag = Expand-Package "$stage\$asset" $stage $version
        Test-Toolchain "$stage\alien\bin" $tag
        $path = "$root\toolchains\$tag.$id"
        [IO.Directory]::Move("$stage\alien", $path)
        $target = $path
        Switch-Current $root $target $tag
        $done = $true
        if ($ModifyPath) { Add-UserPath "$root\current\bin" }
        Write-Host "alien-install: installed alien $tag in $root"
    } finally {
        [Net.ServicePointManager]::SecurityProtocol = $protocol
        if ($target -and -not $done) { Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction SilentlyContinue }
        Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
        $lock.Dispose()
    }
}

# Replace this guard with Install-Alien (-not $NoModifyPath) only after Windows host promotion.
throw 'alien-install: Windows toolchain packages are not available yet.'
