# (C) 2026 nohuto (Noverse)
#
# This PS is a part of the WinConfig documentation
# https://noverse.dev

param([string]$bootid, [switch]$removetientry)

$services = @(
    'WinDefend',
    'WdFilter',
    'WdBoot',
    'WdNisSvc',
    'WdNisDrv',
    'MDCoreSvc',
    'wscsvc',
    'SecurityHealthService'
)

$erroractionpreference = 'Stop'

$systemdir = Join-Path $env:windir 'System32'
$powershell = Join-Path $systemdir 'WindowsPowerShell\v1.0\powershell.exe'
$bcdedit = Join-Path $systemdir 'bcdedit.exe'
$runonce = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'
$tientry = 'HKLM:\SYSTEM\CurrentControlSet\Control\SafeBoot\Minimal\TrustedInstaller'

function invokeChecked([string]$file, [string[]]$arguments) {
    $output = (& $file @arguments 2>&1 | Out-String).Trim()
    if ($lastexitcode -ne 0) { throw "$file exited with ${lastexitcode} - $output" }
    return $output
}

function clearBootSetup {
    try {
        if ($bootid) { $null = invokeChecked $bcdedit @('/delete', $bootid, '/cleanup') }
    } finally {
        try {
            if ($removetientry) { Remove-Item -LiteralPath $tientry }
        } finally {
            Remove-ItemProperty -LiteralPath $runonce -Name $runoncename -ErrorAction SilentlyContinue
        }
    }
}

$arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$pscommandpath`" -bootid $bootid"
if ($removetientry) { $arguments += ' -removetientry' }

$admin = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if (!$admin.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    if (!$bootid) { throw 'Admin rights are required' }

    $process = Start-Process -FilePath $powershell -ArgumentList $arguments -Verb RunAs -Wait -PassThru
    exit $process.ExitCode
}

if (![Environment]::Is64BitProcess) { throw 'use 64 bit PowerShell' }

$mode = Get-ItemPropertyValue 'HKLM:\SYSTEM\CurrentControlSet\Control\SafeBoot\Option' OptionValue -ErrorAction SilentlyContinue

if ($bootid) {
    $runoncename = '*RegKit-' + (Split-Path $psscriptroot -Leaf)
    $regkit = Join-Path $psscriptroot 'regkit.exe'
    $failure = $null

    try {
        if ($mode -ne 1) { throw 'Changes require safemode minimal' }

        foreach ($name in $services) {
            $null = invokeChecked $regkit @(
                '--ti', 'query',
                "HKLM\SYSTEM\CurrentControlSet\Services\$name", '/v', 'Start'
            )
        }

        foreach ($name in $services) {
            $key = "HKLM\SYSTEM\CurrentControlSet\Services\$name"
            $null = invokeChecked $regkit @(
                '--ti', 'add', $key,
                '/v', 'Start', '/t', 'REG_DWORD', '/d', '4', '/f'
            )
            $value = invokeChecked $regkit @('--ti', 'query', $key, '/v', 'Start')

            if ($value -notmatch '(?im)^\s*Start\s+REG_DWORD\s+0x4\s*$') {
                throw "Verification failed for $name"
            }
        }
    } catch {
        $failure = $_
    } finally {
        clearBootSetup
    }

    if ($failure) {
        Write-Host $failure -ForegroundColor Red
        Read-Host 'Press Enter to close, restart manually' | Out-Null
        throw $failure
    }

    $null = invokeChecked (Join-Path $systemdir 'shutdown.exe') @('/r', '/t', '5')
    exit
}

if ($mode) { throw 'Start preparation in normal boot' }

$directory = Join-Path $env:programdata ('RegKit-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$runoncename = '*RegKit-' + (Split-Path $directory -Leaf)
$null = New-Item -ItemType Directory -Path $directory
$null = invokeChecked (Join-Path $systemdir 'icacls.exe') @(
    $directory, '/inheritance:r', '/grant:r',
    '*S-1-5-18:(OI)(CI)F', '*S-1-5-32-544:(OI)(CI)F', '*S-1-5-32-545:(OI)(CI)RX'
)
$regkit = Join-Path $directory 'regkit.exe'

try {
    $candidates = @((Get-Command regkit.exe -CommandType Application -ErrorAction SilentlyContinue).Source)
    $uninstall = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $candidates += Get-ItemProperty $uninstall -ErrorAction SilentlyContinue |
        ? { $_.DisplayName -like 'RegKit*' -and $_.InstallLocation } |
        % { Join-Path $_.InstallLocation 'regkit.exe' }

    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            $help = invokeChecked $candidate @('--help')
            if ($help.Contains('--ti') -and $help.Contains('--backup-restore')) {
                Copy-Item -LiteralPath $candidate -Destination $regkit
                break
            }
        }
    }

    if (!(Test-Path -LiteralPath $regkit)) {
        $zip = Join-Path $directory 'regkit.zip'
        [Net.ServicePointManager]::SecurityProtocol =
            [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -UseBasicParsing -TimeoutSec 120 -OutFile $zip -Uri 'https://github.com/nohuto/regkit/releases/download/v1.2.0/RegKit-Portable-1.2.0-x64.zip'
        if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne
            '1a9e1539f028ce860bca74823e0aa8b0a6604b687a9d86718b29a80d56eaa33f') {
            throw 'RegKit download failed its SHA-256 check'
        }

        Expand-Archive -LiteralPath $zip -DestinationPath $directory
        $exe = @(Get-ChildItem -LiteralPath $directory -Recurse -File -Filter regkit.exe)
        if ($exe.Count -ne 1) { throw 'Cannot find regkit.exe in portable archive' }
        if ($exe[0].FullName -ne $regkit) { Copy-Item -LiteralPath $exe[0].FullName -Destination $regkit }
    }

    foreach ($name in $services) {
        $null = invokeChecked $regkit @(
            '--ti', '--backup-restore', 'query',
            "HKLM\SYSTEM\CurrentControlSet\Services\$name", '/v', 'Start'
        )
    }

    if (!(Test-Path -LiteralPath $tientry)) {
        $removetientry = $true
        $null = New-Item -Path $tientry -Force
        Set-Item -LiteralPath $tientry -Value 'Service'
    } elseif ((Get-Item -LiteralPath $tientry).GetValue('') -ne 'Service') {
        throw 'TrustedInstaller has an unexpected SafeBoot registration'
    }

    $copy = invokeChecked $bcdedit @('/copy', '{current}', '/d', 'RegKit Safe Mode (temporary)')
    $bootid = [regex]::Match($copy, '\{[0-9a-fA-F-]{36}\}').Value
    if (!$bootid) { throw "Cannot find the copied boot entry identifier - $copy" }

    $null = invokeChecked $bcdedit @('/set', $bootid, 'safeboot', 'minimal')
    $null = invokeChecked $bcdedit @('/displayorder', $bootid, '/remove')

    $script = Join-Path $directory 'resume.ps1'
    Copy-Item -LiteralPath $pscommandpath -Destination $script
    $command = "`"$powershell`" -NoProfile -ExecutionPolicy Bypass -File `"$script`" -bootid $bootid"
    if ($removetientry) { $command += ' -removetientry' }
    if ($command.Length -gt 260) { throw 'The RunOnce command exceeds the length limit' }

    if (!(Test-Path -LiteralPath $runonce)) { $null = New-Item -Path $runonce -Force }
    Set-ItemProperty -LiteralPath $runonce -Name $runoncename -Value $command
    $null = invokeChecked $bcdedit @('/bootsequence', $bootid, '/addfirst')

    Write-Host 'Restarting in 10sec, sign in to an administrator account in Safe Mode to continue'
    $null = invokeChecked (Join-Path $systemdir 'shutdown.exe') @('/r', '/t', '10')
} catch {
    clearBootSetup
    throw
}
