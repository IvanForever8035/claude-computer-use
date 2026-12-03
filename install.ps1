#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$InstallDir,
    [string]$ConfigPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Track strict JSON value spans so changing one entry preserves the rest of the file.
$jsonToken = [regex]'\G[ \t\r\n]*(?<token>"(?:[^"\\\x00-\x1F]|\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4}))*"|[{}\[\]:,]|true|false|null|-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?)'

function Get-JsonToken([string]$Text, [int]$Offset) {
    $match = $jsonToken.Match($Text, $Offset)
    if (-not $match.Success) { throw 'Invalid JSON token.' }
    return $match.Groups['token']
}

function Read-JsonValue([string]$Text, [ref]$Offset, [int]$Depth) {
    if ($Depth -gt 128) { throw 'JSON nesting is too deep.' }
    $token = Get-JsonToken $Text $Offset.Value
    $Offset.Value = $token.Index + $token.Length
    $members = $null
    if ($token.Value -eq '{' -or $token.Value -eq '[') {
        $isObject = $token.Value -eq '{'
        $closing = ']'
        if ($isObject) {
            $closing = '}'
            $members = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
        }
        $next = Get-JsonToken $Text $Offset.Value
        if ($next.Value -ne $closing) {
            while ($true) {
                if ($isObject) {
                    $key = Get-JsonToken $Text $Offset.Value
                    if (-not $key.Value.StartsWith('"')) { throw 'Expected a JSON property name.' }
                    $name = [regex]::Unescape($key.Value.Substring(1, $key.Length - 2))
                    if ($members.ContainsKey($name)) { throw 'Duplicate JSON property name.' }
                    $colon = Get-JsonToken $Text ($key.Index + $key.Length)
                    if ($colon.Value -ne ':') { throw 'Expected a JSON colon.' }
                    $Offset.Value = $colon.Index + 1
                }
                $item = Read-JsonValue $Text $Offset ($Depth + 1)
                if ($isObject) { $members.Add($name, $item) }
                $next = Get-JsonToken $Text $Offset.Value
                if ($next.Value -eq $closing) { break }
                if ($next.Value -ne ',') { throw 'Expected a JSON separator.' }
                $Offset.Value = $next.Index + 1
            }
        }
        $Offset.Value = $next.Index + 1
    } elseif ($token.Value -in '}', ']', ',', ':') {
        throw 'Expected a JSON value.'
    }
    return [pscustomobject]@{ Start = $token.Index; End = $Offset.Value; Members = $members }
}

function Read-ConfigObject([string]$Text) {
    $offset = 0
    $root = Read-JsonValue $Text ([ref]$offset) 0
    if ($null -eq $root.Members -or $Text.Substring($offset) -cnotmatch '^[ \t\r\n]*$') {
        throw 'Expected one JSON object.'
    }
    return $root
}

function Test-DesktopExited {
    # Desktop and its Electron child processes normally share the Claude executable name.
    return @(Get-Process | Where-Object { $_.ProcessName -match '^(?:Claude$|Claude-3p|Claude ?Desktop)' }).Count -eq 0
}

function Assert-DesktopExited {
    if (-not (Test-DesktopExited)) {
        throw 'Claude is still running. Quit Claude Desktop from the system tray and close any Claude CLI processes, then retry.'
    }
}

function Get-FullPath([string]$Value) {
    $Value = $Value.Trim().Trim('"')
    $Value = [Environment]::ExpandEnvironmentVariables($Value)
    if ($Value -notmatch '^(?:[a-z]:[\\/]|\\\\[^\\/]+[\\/][^\\/]+)') {
        throw 'Enter a full Windows path.'
    }
    return [IO.Path]::GetFullPath($Value)
}

function Add-JsonMember([string]$Text, $Object, [string]$Member) {
    if ($Object.Members.Count -gt 0) { $Member += ',' }
    return $Text.Insert(($Object.Start + 1), $Member)
}

$stage = $null
$scriptTemp = $null
$configTemp = $null
$backupPath = $null
$backupCreated = $false
$configLock = $null
try {
    if (-not $PSBoundParameters.ContainsKey('ConfigPath')) {
        Write-Host 'In your current Claude Desktop, use Settings > Developer > Edit config to locate the JSON file.'
        Write-Host 'Copy its full path, then quit Claude Desktop completely using Quit from the tray.'
        $ConfigPath = Read-Host 'Paste that exact config file path'
    }
    Assert-DesktopExited
    $configFile = Get-FullPath $ConfigPath
    if ([IO.Path]::GetFileName($configFile) -ine 'claude_desktop_config.json' -or -not [IO.File]::Exists($configFile)) {
        throw 'Select the existing claude_desktop_config.json identified by Edit config.'
    }
    if ([IO.File]::GetAttributes($configFile) -band [IO.FileAttributes]::ReparsePoint) {
        throw 'Select the actual config file instead of a file link.'
    }

    $configDir = [IO.Path]::GetDirectoryName($configFile)
    if (-not $PSBoundParameters.ContainsKey('InstallDir')) {
        $InstallDir = Read-Host 'Install folder (Enter for %LOCALAPPDATA%\Claude)'
    }
    if ([string]::IsNullOrWhiteSpace($InstallDir)) { $installDir = Join-Path $env:LOCALAPPDATA 'Claude' }
    else { $installDir = Get-FullPath $InstallDir }
    $checkout = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\')
    if ($installDir.Equals($checkout, [StringComparison]::OrdinalIgnoreCase) -or
        $installDir.StartsWith(($checkout + '\'), [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Choose an installation folder outside the source checkout.'
    }
    $sourceScript = Join-Path $PSScriptRoot 'desktop.ps1'
    if (-not [IO.File]::Exists($sourceScript)) { throw 'desktop.ps1 is missing beside the installer.' }
    $installedScript = Join-Path $installDir 'desktop.ps1'

    $stage = 'Acquire the installation lock. If another installer is running, wait for it to finish.'
    $lockPath = Join-Path $configDir '.computer-use-install.lock'
    $configLock = [IO.FileStream]::new($lockPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None, 1, [IO.FileOptions]::DeleteOnClose)
    $stage = $null
    Assert-DesktopExited
    $stage = 'Read and validate the selected configuration. Check that it is valid UTF-8 JSON with a JSON object for mcpServers.'
    $original = [IO.File]::ReadAllBytes($configFile)
    $hasBom = $original.Length -ge 3 -and $original[0] -eq 239 -and $original[1] -eq 187 -and $original[2] -eq 191
    $bodyStart = 0
    if ($hasBom) { $bodyStart = 3 }
    $utf8 = [Text.UTF8Encoding]::new($hasBom, $true)
    $text = $utf8.GetString($original, $bodyStart, ($original.Length - $bodyStart))
    $root = Read-ConfigObject $text
    $entryJson = ConvertTo-Json -Compress -InputObject ([ordered]@{
        command = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        args = @('-NoLogo', '-NoProfile', '-NonInteractive', '-STA', '-File', $installedScript)
    })
    $servers = $null
    if ($root.Members.TryGetValue('mcpServers', [ref]$servers)) {
        if ($null -eq $servers.Members) { throw 'mcpServers is not an object.' }
        $desktop = $null
        if ($servers.Members.TryGetValue('desktop', [ref]$desktop)) {
            $updated = $text.Remove($desktop.Start, ($desktop.End - $desktop.Start)).Insert($desktop.Start, $entryJson)
        } else {
            $updated = Add-JsonMember $text $servers ('"desktop":' + $entryJson)
        }
    } else {
        $updated = Add-JsonMember $text $root ('"mcpServers":{"desktop":' + $entryJson + '}')
    }
    $newRoot = Read-ConfigObject $updated
    $newDesktop = $newRoot.Members['mcpServers'].Members['desktop']
    if ($updated.Substring($newDesktop.Start, ($newDesktop.End - $newDesktop.Start)) -cne $entryJson) {
        throw 'Could not locate the updated desktop entry.'
    }

    $stage = 'Stage desktop.ps1 and the updated configuration.'
    [void][IO.Directory]::CreateDirectory($installDir)
    $id = [Guid]::NewGuid().ToString('N')
    $scriptTemp = Join-Path $installDir ('.desktop-' + $id + '.tmp')
    [IO.File]::Copy($sourceScript, $scriptTemp)
    $configTemp = Join-Path $configDir ('.claude-desktop-' + $id + '.tmp')
    $backupPath = $configFile + '.' + [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssZ') + '.' + $id + '.bak'
    [IO.File]::WriteAllText($configTemp, $updated, $utf8)

    $stage = $null
    Assert-DesktopExited
    $stage = 'Copy and verify desktop.ps1 in the installation folder.'
    if ([IO.File]::Exists($installedScript)) {
        [IO.File]::Replace($scriptTemp, $installedScript, [NullString]::Value)
    } else {
        [IO.File]::Move($scriptTemp, $installedScript)
    }
    if ((Get-FileHash -LiteralPath $installedScript).Hash -cne (Get-FileHash -LiteralPath $sourceScript).Hash) {
        throw 'The installed script differs from its source.'
    }

    $stage = 'Check that the selected configuration has remained unchanged.'
    $originalBytes = [Convert]::ToBase64String($original)
    if ([Convert]::ToBase64String([IO.File]::ReadAllBytes($configFile)) -cne $originalBytes) {
        throw 'The configuration changed during installation.'
    }
    $stage = $null
    Assert-DesktopExited
    $stage = 'Replace the configuration and read back both the config and its backup.'
    [IO.File]::Replace($configTemp, $configFile, $backupPath)
    $backupCreated = $true
    $backupBytes = [Convert]::ToBase64String([IO.File]::ReadAllBytes($backupPath))
    $expected = [byte[]]($utf8.GetPreamble() + $utf8.GetBytes($updated))
    $readBack = [IO.File]::ReadAllBytes($configFile)
    if ($backupBytes -cne $originalBytes -or [Convert]::ToBase64String($readBack) -cne [Convert]::ToBase64String($expected)) {
        throw 'Configuration or backup read-back differs from the expected bytes.'
    }
    Write-Host "Installed: $installedScript"
    Write-Host "Backup:    $backupPath"
    Write-Host 'Restart Claude Desktop, then check that the local desktop MCP server is connected.'
} catch {
    # Exceptions from JSON and file APIs can contain configuration data. Print only our stage labels.
    if ($stage) { [Console]::Error.WriteLine("Installation failed. $stage") }
    else { [Console]::Error.WriteLine($_.Exception.Message) }
    if ($backupCreated -or ($backupPath -and [IO.File]::Exists($backupPath))) {
        [Console]::Error.WriteLine("Configuration backup: $backupPath")
    }
    exit 1
} finally {
    if ($null -ne $configLock) { $configLock.Dispose() }
    foreach ($temporaryPath in @($scriptTemp, $configTemp)) {
        if ($temporaryPath -and [IO.File]::Exists($temporaryPath)) {
            Remove-Item -LiteralPath $temporaryPath -Force -ErrorAction SilentlyContinue
        }
    }
}
exit 0
