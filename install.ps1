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
    $PSNativeCommandUseErrorActionPreference = $false # Report exit codes below, even if a profile sets this.
    $asset = 'alien-windows-x86_64.zip'
    $tools = 'alien', 'alien-run', 'alien-compiler', 'alien-fmt'
    $tagPattern = '\Av(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-rc\.(0|[1-9][0-9]*))?\z'

    # Follow redirects by hand so that every hop must be HTTPS. The timeouts bound each request and read, not the whole download.
    function Save-Url([string]$Url, [string]$Path) {
        $uri = [Uri]$Url
        for ($hop = 0; $hop -lt 10; $hop++) {
            if ($uri.Scheme -cne 'https') { throw "alien-install: refusing non-HTTPS URL $uri" }
            $request = [Net.HttpWebRequest][Net.WebRequest]::Create($uri)
            $request.AllowAutoRedirect = $false
            $request.UserAgent = 'alien-install'
            $request.Timeout = 30000; $request.ReadWriteTimeout = 30000
            try { $response = $request.GetResponse() } catch { throw "alien-install: download failed: $Url ($($_.Exception.Message))" }
            try {
                $status = [int]$response.StatusCode
                if ($status -ge 300 -and $status -lt 400 -and $response.Headers['Location']) {
                    $uri = [Uri]::new($uri, [string]$response.Headers['Location'])
                    continue
                }
                if ($status -ne 200) { throw "alien-install: download failed: $Url (HTTP $status)" }
                $file = [IO.File]::Create($Path)
                try { $response.GetResponseStream().CopyTo($file) } catch { throw "alien-install: download failed: $Url ($($_.Exception.Message))" } finally { $file.Dispose() }
                return
            } finally { $response.Close() }
        }
        throw "alien-install: too many redirects: $Url"
    }

    function Test-Checksum([string]$Name, [string]$Dir) {
        $entries = @([IO.File]::ReadAllLines("$Dir\SHA256SUMS.txt") | Where-Object { ($_ -split '\s+\*?', 2)[-1] -ceq $Name })
        if ($entries.Count -ne 1 -or $entries[0] -cnotmatch '\A[0-9a-f]{64} [ *]') {
            throw "alien-install: SHA256SUMS.txt must list $Name exactly once"
        }
        # Get-FileHash can be missing when 5.1 inherits the module path of PowerShell 7.
        $file = [IO.File]::OpenRead("$Dir\$Name")
        try { $got = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($file)).Replace('-', '') } finally { $file.Dispose() }
        if ($got -ine $entries[0].Substring(0, 64)) {
            throw "alien-install: checksum mismatch for $Name; if a release was just published, retry"
        }
    }

    # Check every entry, extract, return the tag. .NET Framework before 4.7.2 lacks ExternalAttributes but makes no links.
    function Expand-Package([string]$Zip, [string]$Dir, [string]$Version) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [IO.Compression.ZipFile]::OpenRead($Zip)
        try {
            foreach ($entry in $archive.Entries) {
                $kind = if ($entry.PSObject.Properties['ExternalAttributes']) { ($entry.ExternalAttributes -shr 16) -band 0xF000 } else { 0 }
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
        try { $output = & "$Bin\alien.exe" --version; $first = $LASTEXITCODE; $null = & "$Bin\alien-run.exe" --help }
        catch { throw "alien-install: $Tag failed its smoke test in $Bin" }
        if ($first -ne 0 -or $LASTEXITCODE -ne 0 -or "$output" -cne "alien $Tag") { throw "alien-install: $Tag failed its smoke test in $Bin" }
    }

    # Toolchain name behind a junction made by this installer, empty when nothing exists. The rest belongs to the user.
    function Test-Link([string]$Path) {
        try { $attributes = [int][IO.File]::GetAttributes($Path) }
        catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] { return '' }
        if ($attributes -band 0x400) {
            $link = [string]@((Get-Item -LiteralPath $Path -Force).Target)[0]
            $prefix = "$root\toolchains\"
            if ($link.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and
                $link.Substring($prefix.Length) -cmatch '\A(v[0-9.]+(?:-rc\.[0-9]+)?)\.[a-f0-9]{8}\z' -and
                $Matches[1] -cmatch $tagPattern) { return $link.Substring($prefix.Length) }
        }
        throw "alien-install: refusing to replace existing $Path"
    }

    # Windows cannot replace a junction in one step: keep the old one as current.old until the new one works.
    # Undo in finally, which also runs on Ctrl+C, only the moves this run completed. After a kill, the next run repairs.
    function Switch-Current([string]$Root, [string]$Target, [string]$Tag) {
        $current = "$Root\current"; $old = "$Root\current.old"; $new = "$Root\current.new"
        if (Test-Link $new) { [IO.Directory]::Delete($new) }; if (Test-Link $old) { throw "alien-install: $old appeared while downloading" }
        $hadOld = Test-Link $current; $works = $false; $movedOld = $false; $movedNew = $false
        try {
            $null = New-Item -ItemType Junction -Path $new -Target $Target
            if ($hadOld) { [IO.Directory]::Move($current, $old); $movedOld = $true }
            [IO.Directory]::Move($new, $current); $movedNew = $true
            Test-Toolchain "$current\bin" $Tag
            $works = $true
        } finally {
            if (-not $works) {
                if ($movedNew -and (Test-Link $current) -ceq [IO.Path]::GetFileName($Target)) { [IO.Directory]::Delete($current) }
                if ($movedOld -and -not [IO.Directory]::Exists($current) -and -not [IO.File]::Exists($current) -and (Test-Link $old) -ceq $hadOld) { [IO.Directory]::Move($old, $current) }
                if ([IO.Directory]::Exists($new)) { [IO.Directory]::Delete($new) } # Perhaps not a junction yet.
            }
        }
        try { if ($movedOld -and (Test-Link $old) -ceq $hadOld) { [IO.Directory]::Delete($old) } } catch { Write-Warning "alien-install: could not remove $old" -WarningAction Continue }
    }

    # Edit the raw registry value to keep entries such as %USERPROFILE%\bin. Windows expands them only in ExpandString.
    function Add-UserPath([string]$Bin) {
        $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
        try {
            $path = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            $kind = if ($key.GetValueNames() -contains 'Path') { $key.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
            if ($kind -ne 'String' -and $kind -ne 'ExpandString') { throw "alien-install: the user PATH has registry type $kind" }
            $parts = @($path -split ';' | ForEach-Object { $(if ($kind -eq 'ExpandString') { [Environment]::ExpandEnvironmentVariables($_) } else { $_ }).TrimEnd('\') })
            $changed = $parts -notcontains $Bin
            if ($changed) { $key.SetValue('Path', "$Bin;$path".TrimEnd(';'), $kind); Write-Host "alien-install: added $Bin to the user PATH" }
            if (($env:Path -split ';') -notcontains $Bin) { $env:Path = "$Bin;$env:Path".TrimEnd(';') }
            if ($changed) { # Tell running programs (WM_SETTINGCHANGE) so that new terminals see the change.
                $signature = '[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr ' +
                    'SendMessageTimeout(IntPtr w, uint m, UIntPtr p, string l, uint f, uint t, out UIntPtr r);'
                $result = [UIntPtr]::Zero; $user32 = 'AlienInstall.User32' -as [type] # Already defined on a second run.
                if (-not $user32) { $user32 = Add-Type -MemberDefinition $signature -Name User32 -Namespace AlienInstall -PassThru }
                $null = $user32::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, 'Environment', 2, 5000, [ref]$result)
            }
        } finally { $key.Dispose() }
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
    $base = 'https://github.com/alienlang/alien/releases/' + $(if ($version -ceq 'latest') { 'latest/download' } else { "download/$version" })

    $toolchains = [IO.Directory]::CreateDirectory("$root\toolchains")
    if ([int]$toolchains.Attributes -band 0x400) { throw "alien-install: refusing to use linked $root\toolchains" }
    $lock = $null; $stage = $null; $target = $null; $protocol = [Net.ServicePointManager]::SecurityProtocol
    try {
        # The open handle is the lock, not the file, so neither a killed process nor a power cut leaves it held.
        # .NET Framework also has a FileSystemRights constructor, so enum names passed as strings would be ambiguous.
        try { $lock = [IO.FileStream]::new("$root\.install.lock", [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None, 1, [IO.FileOptions]::DeleteOnClose) }
        catch { throw "alien-install: another install is using $root ($($_.Exception.Message))" }
        do { $id = [Guid]::NewGuid().ToString('N').Substring(0, 8) } while ([IO.Directory]::GetFileSystemEntries("$root\toolchains", "*.$id"))
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $active = Test-Link "$root\current"
        if (Test-Link "$root\current.new") { [IO.Directory]::Delete("$root\current.new") }
        if (Test-Link "$root\current.old") { # An earlier run was killed. Keep current only if it works.
            try { Test-Toolchain "$root\current\bin" ($active -replace '\.[a-f0-9]{8}\z'); $works = $true } catch { $works = $false }
            if ($active -and -not $works) { [IO.Directory]::Delete("$root\current") }
            if ($works) { [IO.Directory]::Delete("$root\current.old") } else { [IO.Directory]::Move("$root\current.old", "$root\current") }
        }
        $stageDir = "$root\toolchains\.stage.$id"; $null = New-Item -ItemType Directory -Path $stageDir; $stage = $stageDir
        Write-Host "alien-install: downloading $version for windows-x86_64"
        Save-Url "$base/SHA256SUMS.txt" "$stage\SHA256SUMS.txt"
        Save-Url "$base/$asset" "$stage\$asset"
        Test-Checksum $asset $stage
        $tag = Expand-Package "$stage\$asset" $stage $version
        Test-Toolchain "$stage\alien\bin" $tag
        $destination = "$root\toolchains\$tag.$id"
        for ($try = 1; ; $try++) { # Virus scanners can briefly hold new files open.
            try { [IO.Directory]::Move("$stage\alien", $destination); $target = $destination; break }
            catch { if ($try -ge 10) { throw "alien-install: could not move the new toolchain into place ($($_.Exception.Message))" }; Start-Sleep -Milliseconds 300 }
        }
        Switch-Current $root $target $tag
        try { if ($ModifyPath) { Add-UserPath "$root\current\bin" } }
        catch { Write-Warning "alien-install: check that the user PATH contains $root\current\bin ($($_.Exception.Message))" -WarningAction Continue }
        Write-Host "alien-install: installed alien $tag in $root; open a new terminal or run $root\current\bin\alien.exe --version"
    } finally { # Never remove a toolchain that a junction names in full, or may name. Cleanup errors keep no lock.
        try {
            [Net.ServicePointManager]::SecurityProtocol = $protocol
            if ($target) { $name = [IO.Path]::GetFileName($target)
                if (@('current', 'current.old', 'current.new' | ForEach-Object { try { Test-Link "$root\$_" } catch { $name } }) -notcontains $name) {
                    Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction SilentlyContinue } }
            if ($stage) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
        } finally { if ($lock) { $lock.Dispose() } }
    }
}

# Replace this guard with Install-Alien (-not $NoModifyPath) only after Windows host promotion.
throw 'alien-install: Windows toolchain packages are not available yet.'
