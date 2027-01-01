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
function Connect-AllDiscoveredPhones {
    param([string]$AdbPath, [int]$WaitSeconds = 25)
    $seen = @{}
    $deadline = (Get-Date).AddSeconds($WaitSeconds)
    Write-Log ("Discovering ALL advertised wireless ADB endpoints for up to " + $WaitSeconds + " seconds.")
    do {
        $current = @(Get-MdnsEndpoints -AdbPath $AdbPath | Sort-Object -Unique)
        foreach ($endpoint in $current) {
            if (-not $seen.ContainsKey($endpoint)) {
                $seen[$endpoint] = 0
                Write-Log ("mDNS endpoint discovered: " + $endpoint)
            }
            if ($seen[$endpoint] -ge 3) { continue }
            $seen[$endpoint]++
            $out = @(& $AdbPath connect $endpoint 2>&1)
            foreach ($line in $out) { Write-Log ("ADB CONNECT " + $endpoint + ": " + $line) }
        }
        $devices = @(Get-ConnectedDevices -AdbPath $AdbPath)
        $g85 = @($devices | Where-Object { (Normalize-Model $_.Model) -eq 'moto g85 5g' }).Count
        $g54 = @($devices | Where-Object { (Normalize-Model $_.Model) -eq 'moto g54 5g' }).Count
        if ($g85 -gt 0 -and $g54 -gt 0) { break }
        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $deadline)
    return @(Get-ConnectedDevices -AdbPath $AdbPath)
}
function Get-ConnectedDevices {
    param([string]$AdbPath)
    $lines = @(& $AdbPath devices -l 2>&1)
    foreach ($line in $lines) {
        $deviceLine = [string]$line
        if ($deviceLine -match '^\s*(\S+)\s+device\s+.*?\bmodel:(\S+)') {
            [pscustomobject]@{ Serial = $Matches[1]; Model = $Matches[2] }
        }
    }
}
function Invoke-Pairing {
    param([string]$AdbPath, [string]$PhoneLabel)
    Write-Host ''
    Write-Host ("PAIR " + $PhoneLabel)
    Write-Host 'On this phone, enable Developer options > Wireless debugging.'
    Write-Host 'Choose Pair device with pairing code and keep that screen open.'
    Write-Host 'Enter the IP:PAIRING-PORT shown on that pairing screen (not the connect port).'
    $pairAddress = Read-Host 'Pairing address (IP:port)'
    if ($pairAddress -notmatch '^(?:\d{1,3}\.){3}\d{1,3}:[1-9]\d{0,4}$') {
        Write-Log ("Pairing cancelled for " + $PhoneLabel + ": invalid pairing address.")
        return $false
    }
    $pairCode = Read-Host 'Six-digit pairing code'
    if ($pairCode -notmatch '^\d{6}$') {
        Write-Log ("Pairing cancelled for " + $PhoneLabel + ": invalid code format.")
        return $false
    }
    Write-Log ("Pairing " + $PhoneLabel + " at " + $pairAddress + "; code deliberately not logged.")
    $pairOutput = @(& $AdbPath pair $pairAddress $pairCode 2>&1)
    $pairExit = $LASTEXITCODE
    $pairCode = $null
    foreach ($line in $pairOutput) { Write-Log ("ADB PAIR " + $PhoneLabel + ": " + $line) }
    if ($pairExit -ne 0 -or (($pairOutput -join ' ') -notmatch '(?i)successfully paired')) {
        Write-Log ("Pairing failed for " + $PhoneLabel + "; adb exit code " + $pairExit + ".")
        return $false
    }
    Write-Log ("Pairing authorization saved for " + $PhoneLabel + ".")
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

    $targets = @(
        [pscustomobject]@{ Label = 'Moto G85'; Expected = 'moto g85 5G'; Window = 'Moto-G85' },
        [pscustomobject]@{ Label = 'Moto G54'; Expected = 'moto g54 5G'; Window = 'Moto-G54' }
    )

    # Discover and connect every advertised endpoint. Never stop after the first
    # phone: the G85 and G54 advertise independent, changing mDNS endpoints.
    $connectedDevices = @(Connect-AllDiscoveredPhones -AdbPath $adb -WaitSeconds 25)

    # If a model is still missing, offer one explicit pairing attempt for that
    # model only. Pairing credentials are ephemeral and are never persisted.
    foreach ($target in $targets) {
        $present = @($connectedDevices | Where-Object {
            (Normalize-Model $_.Model) -eq (Normalize-Model $target.Expected)
        }).Count -gt 0
        if (-not $present) {
            Write-Log ("MISSING: " + $target.Label + " is not currently connected.")
            Write-Host ''
            Write-Host ($target.Label + ' is not connected.')
            Write-Host 'If Wireless debugging is OFF, turn it ON first. The launcher cannot switch it on remotely.'
            Write-Host 'If this PC is already listed under Paired devices, do NOT pair again; check that Wireless debugging is ON.'
            Write-Host 'If this PC is not listed under Paired devices, pair this phone now.'
            $answer = Read-Host 'Is this PC already listed under Paired devices? (Y/N)'
            if ($answer -match '^(?i)y') {
                Write-Log ($target.Label + ': PC reportedly already paired; will rediscover without re-pairing.')
            } elseif ($answer -match '^(?i)n') {
                if (-not (Invoke-Pairing -AdbPath $adb -PhoneLabel $target.Label)) {
                    Write-Log ("Pairing did not complete for " + $target.Label + ".")
                }
            } else {
                Write-Log ("No valid pairing selection supplied for " + $target.Label + ".")
            }
            $connectedDevices = @(Connect-AllDiscoveredPhones -AdbPath $adb -WaitSeconds 30)
        }
    }

    $connectedDevices = @(Get-ConnectedDevices -AdbPath $adb)
    foreach ($device in $connectedDevices) {
        Write-Log ("ADB DEVICE: serial=" + $device.Serial + "; model=" + $device.Model)
    }

    $launchCount = 0
    foreach ($target in $targets) {
        $device = $connectedDevices | Where-Object {
            (Normalize-Model $_.Model) -eq (Normalize-Model $target.Expected)
        } | Select-Object -First 1
        if (-not $device) {
            Write-Log ("NOT CONNECTED: " + $target.Label + " (" + $target.Expected + ").")
            continue
        }
        Write-Log ("VERIFIED: " + $target.Label + "; serial=" + $device.Serial + "; model=" + $device.Model)
        $state = (@(& $adb -s $device.Serial get-state 2>&1) -join ' ').Trim()
        if ($state -ne 'device') {
            Write-Log ("ERROR: ADB state for " + $target.Label + " is " + $state + "; scrcpy not started.")
            continue
        }
        try {
            $arguments = @('-s', $device.Serial, ('--window-title=' + $target.Window))
            $process = Start-Process -FilePath $scrcpy -ArgumentList $arguments -PassThru
            Start-Sleep -Seconds 2
            $process.Refresh()
            if ($process.HasExited) {
                Write-Log ("ERROR: scrcpy " + $target.Label + " exited; code=" + $process.ExitCode + ".")
            } else {
                Write-Log ("SUCCESS: scrcpy running for " + $target.Label + "; PID=" + $process.Id + ".")
                $launchCount++
            }
        } catch {
            Write-Log ("ERROR: scrcpy start failed for " + $target.Label + ": " + $_.Exception.Message)
        }
    }
    Write-Log ("Finished. scrcpy windows running: " + $launchCount + " of " + $targets.Count + ".")
    Write-Log ("Diagnostic log: " + $logPath)
    if ($launchCount -ne $targets.Count) {
        Write-Log 'RESULT: One or more phones remain unavailable. See the per-device diagnostics above.'
        exit 2
    }
    exit 0
} catch {
    Write-Log ("FATAL ERROR: " + $_.Exception.Message)
    Write-Log ("Stack: " + $_.ScriptStackTrace)
    Write-Log ("Diagnostic log: " + $logPath)
    exit 1
}
