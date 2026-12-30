[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$Root)

$ErrorActionPreference = 'Stop'
$Root = [System.IO.Path]::GetFullPath($Root)
$logDirectory = Join-Path $env:LOCALAPPDATA 'SSMobileView'
New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$logPath = Join-Path $logDirectory "scrcpy-launch-$stamp.log"

function Write-Log {
    param([string]$Message)
    $line = '{0}  {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'), $Message
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}
function Normalize-Model {
    param([string]$Value)
    return (($Value -replace '_', ' ' -replace '\s+', ' ').Trim().ToLowerInvariant())
}
function Resolve-Executable {
    param([string[]]$Candidates, [string]$CommandName)
    foreach ($candidate in $Candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }
    $command = Get-Command $CommandName -ErrorAction SilentlyContinue
    if ($command -and $command.Source) { return $command.Source }
    return $null
}
function Test-TcpEndpoint {
    param([string]$Endpoint, [int]$TimeoutMs = 1800)
    $parts = $Endpoint -split ':'
    if ($parts.Count -ne 2) { return $false }
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $async = $client.BeginConnect($parts[0], [int]$parts[1], $null, $null)
        if (-not $async.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) { return $false }
        $client.EndConnect($async)
        return $client.Connected
    } catch { return $false }
    finally { $client.Close() }
}
function Get-MdnsEndpoints {
    param([string]$AdbPath)
    $lines = @(& $AdbPath mdns services 2>&1)
    foreach ($line in $lines) {
        $service = [string]$line
        if ($service -match '_adb-tls-connect\._tcp') {
            $match = [regex]::Match($service, '(?<endpoint>(?:\d{1,3}\.){3}\d{1,3}:\d+)')
            if ($match.Success) { $match.Groups['endpoint'].Value }
        }
    }
}
function Invoke-Pairing {
    param([string]$AdbPath, [string]$ConnectEndpoint)
    Write-Host ''
    Write-Host 'ANDROID WIRELESS DEBUGGING PAIRING'
    Write-Host 'On the phone: Settings > Developer options > Wireless debugging.'
    Write-Host 'Choose Pair device with pairing code and keep that screen open.'
    Write-Host 'Use the IP and PAIRING port shown there, not the connect port.'
    $pairAddress = Read-Host 'Pairing address, for example 192.168.0.61:37123'
    if ($pairAddress -notmatch '^(?:\d{1,3}\.){3}\d{1,3}:[1-9]\d{0,4}$') {
        Write-Log 'Pairing cancelled: invalid pairing address.'
        return $false
    }
    $pairCode = Read-Host 'Six-digit pairing code'
    if ($pairCode -notmatch '^\d{6}$') {
        Write-Log 'Pairing cancelled: code must contain six digits.'
        return $false
    }
    Write-Log ("Running ADB pair against " + $pairAddress + "; code is not logged.")
    $pairOutput = @(& $AdbPath pair $pairAddress $pairCode 2>&1)
    $pairExit = $LASTEXITCODE
    $pairCode = $null
    foreach ($line in $pairOutput) { Write-Log ("ADB PAIR: " + $line) }
    if ($pairExit -ne 0 -or (($pairOutput -join ' ') -notmatch '(?i)successfully paired')) {
        Write-Log ("Pairing failed; adb exit code " + $pairExit + ".")
        return $false
    }
    Write-Log 'Pairing succeeded. Reconnecting to the current wireless-debugging endpoint.'
    Start-Sleep -Seconds 2
    $current = @(Get-MdnsEndpoints -AdbPath $AdbPath | Sort-Object -Unique)
    if ($current.Count -eq 0) { $current = @($ConnectEndpoint) }
    foreach ($endpoint in $current) {
        $out = @(& $AdbPath connect $endpoint 2>&1)
        foreach ($line in $out) { Write-Log ("ADB CONNECT AFTER PAIR " + $endpoint + ": " + $line) }
    }
    return $true
}

try {
    Write-Log '============================================================'
    Write-Log 'SCRCPY launcher started.'
    Write-Log ("Root: " + $Root)
    Write-Log ("Computer: " + $env:COMPUTERNAME)
    Write-Log ("User: " + $env:USERNAME)
    Write-Log ("PowerShell: " + $PSVersionTable.PSVersion)
    $adbCandidates = @(
        (Join-Path $Root 'adb.exe'),
        (Join-Path $env:ProgramFiles 'platform-tools\adb.exe'),
        (Join-Path $env:ProgramFiles 'scrcpy-win64-v3.3.4\adb.exe')
    )
    $scrcpyCandidates = @(
        (Join-Path $Root 'scrcpy.exe'),
        (Join-Path $env:ProgramFiles 'scrcpy-win64-v3.3.4\scrcpy.exe')
    )
    $adb = Resolve-Executable -Candidates $adbCandidates -CommandName 'adb.exe'
    $scrcpy = Resolve-Executable -Candidates $scrcpyCandidates -CommandName 'scrcpy.exe'
    if (-not $adb) { throw 'adb.exe was not found.' }
    if (-not $scrcpy) { throw 'scrcpy.exe was not found.' }
    Write-Log ("ADB executable: " + $adb)
    Write-Log ("scrcpy executable: " + $scrcpy)
    foreach ($line in @(& $adb version 2>&1)) { Write-Log ("ADB VERSION: " + $line) }
    foreach ($line in @(& $adb start-server 2>&1)) { Write-Log ("ADB SERVER: " + $line) }

    $reachable = @()
    $deadline = (Get-Date).AddSeconds(20)
    Write-Log 'Discovering current ADB wireless endpoints for up to 20 seconds.'
    do {
        $endpoints = @(Get-MdnsEndpoints -AdbPath $adb | Sort-Object -Unique)
        foreach ($endpoint in $endpoints) {
            if ($reachable -contains $endpoint) { continue }
            Write-Log ("mDNS endpoint: " + $endpoint)
            if (Test-TcpEndpoint -Endpoint $endpoint) {
                Write-Log ("TCP PASS: " + $endpoint)
                $reachable += $endpoint
            } else {
                Write-Log ("TCP FAIL: " + $endpoint)
            }
        }
        if ($reachable.Count -gt 0) { break }
        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $deadline)

    foreach ($endpoint in $reachable) {
        $connected = $false
        for ($attempt = 1; $attempt -le 3; $attempt++) {
            $out = @(& $adb connect $endpoint 2>&1)
            foreach ($line in $out) { Write-Log ("ADB CONNECT " + $endpoint + ": " + $line) }
            if (($out -join ' ') -match '(?i)connected to|already connected to') {
                $connected = $true
                break
            }
            Start-Sleep -Seconds 2
        }
        if (-not $connected) {
            Write-Log ("ADB connection failed for " + $endpoint + "; requesting Android pairing.")
            [void](Invoke-Pairing -AdbPath $adb -ConnectEndpoint $endpoint)
        }
    }

    Start-Sleep -Seconds 2
    $deviceLines = @(& $adb devices -l 2>&1)
    foreach ($line in $deviceLines) { Write-Log ("ADB DEVICE: " + $line) }
    $connectedDevices = @()
    foreach ($line in $deviceLines) {
        $deviceLine = [string]$line
        if ($deviceLine -match '^\s*(\S+)\s+device\s+.*?\bmodel:(\S+)') {
            $connectedDevices += [pscustomobject]@{ Serial = $Matches[1]; Model = $Matches[2] }
        }
    }
    $targets = @(
        [pscustomobject]@{ Label = 'Moto G85'; Expected = 'moto g85 5G'; Window = 'Moto-G85' },
        [pscustomobject]@{ Label = 'Moto G54'; Expected = 'moto g54 5G'; Window = 'Moto-G54' }
    )
    $launchCount = 0
    foreach ($target in $targets) {
        $device = $connectedDevices | Where-Object {
            (Normalize-Model $_.Model) -eq (Normalize-Model $target.Expected)
        } | Select-Object -First 1
        if (-not $device) {
            Write-Log ("NOT FOUND: " + $target.Label + " is not authorized/connected in ADB.")
            continue
        }
        Write-Log ("FOUND: " + $target.Label + "; serial=" + $device.Serial + "; model=" + $device.Model)
        $state = (@(& $adb -s $device.Serial get-state 2>&1) -join ' ').Trim()
        if ($state -ne 'device') {
            Write-Log ("ERROR: ADB state for " + $target.Label + " is " + $state + "; scrcpy not started.")
            continue
        }
        $stdoutPath = Join-Path $logDirectory ("scrcpy-" + $target.Window + "-" + $stamp + ".stdout.log")
        $stderrPath = Join-Path $logDirectory ("scrcpy-" + $target.Window + "-" + $stamp + ".stderr.log")
        try {
            $process = Start-Process -FilePath $scrcpy -ArgumentList @('-s', $device.Serial) -PassThru -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
            Start-Sleep -Seconds 2
            $process.Refresh()
            if ($process.HasExited) {
                Write-Log ("ERROR: scrcpy " + $target.Label + " exited; code=" + $process.ExitCode + ".")
                if (Test-Path -LiteralPath $stderrPath) {
                    foreach ($line in (Get-Content -LiteralPath $stderrPath -ErrorAction SilentlyContinue)) { Write-Log ("SCRCPY STDERR: " + $line) }
                }
            } else {
                Write-Log ("SUCCESS: scrcpy running for " + $target.Label + "; PID=" + $process.Id + ".")
                $launchCount++
            }
        } catch {
            Write-Log ("ERROR: scrcpy start failed for " + $target.Label + ": " + $_.Exception.Message)
        }
    }
    Write-Log ("Finished. Running scrcpy process count: " + $launchCount + ".")
    Write-Log ("Diagnostic log: " + $logPath)
    if ($launchCount -eq 0) {
        Write-Log 'RESULT: No phone window opened. Pairing/connection must succeed before scrcpy can launch.'
        exit 2
    }
    exit 0
} catch {
    Write-Log ("FATAL ERROR: " + $_.Exception.Message)
    Write-Log ("Stack: " + $_.ScriptStackTrace)
    Write-Log ("Diagnostic log: " + $logPath)
    exit 1
}
