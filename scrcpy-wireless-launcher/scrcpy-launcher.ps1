[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Root
)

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
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

function Invoke-WirelessPairingRecovery {
    param([string]$AdbPath, [string]$FailedEndpoint)
    Write-Host ''
    Write-Host '============================================================'
    Write-Host 'ANDROID WIRELESS DEBUGGING PAIRING RECOVERY'
    Write-Host '============================================================'
    Write-Host 'ADB can reach the phone network port, but Android has not accepted this PC connection.'
    Write-Host 'On the phone: Settings > System > Developer options > Wireless debugging.'
    Write-Host 'Under Paired devices, remove this PC (ILLU-MINATI) if it is already listed.'
    Write-Host 'Then select Pair device with pairing code and keep that screen open.'
    Write-Host 'Enter the IP:PAIRING-PORT shown on that pairing screen below.'
    $pairAddress = Read-Host 'Phone pairing address (example 192.168.0.61:37123)'
    if ($pairAddress -notmatch '^((?:\d{1,3}\.){3}\d{1,3}):([1-9]\d{0,4})
try {
    Write-Log '============================================================'
    Write-Log 'SCRCPY launcher started. This run records diagnostics persistently.'
    Write-Log "Root: $Root"
    Write-Log "Computer: $env:COMPUTERNAME"
    Write-Log "User: $env:USERNAME"
    Write-Log "PowerShell: $($PSVersionTable.PSVersion)"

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

    if (-not $adb) { throw 'adb.exe was not found in the launcher folder, known install folders, or PATH.' }
    if (-not $scrcpy) { throw 'scrcpy.exe was not found in the launcher folder, known install folders, or PATH.' }
    Write-Log "ADB executable: $adb"
    Write-Log "scrcpy executable: $scrcpy"

    $adbVersion = @(& $adb version 2>&1)
    foreach ($line in $adbVersion) { Write-Log "ADB VERSION: $line" }

    Write-Log 'Starting ADB server...'
    $serverOutput = @(& $adb start-server 2>&1)
    foreach ($line in $serverOutput) { Write-Log "ADB SERVER: $line" }

    # mDNS is only discovery. Verify the advertised TCP endpoint before asking ADB
    # to connect, and keep refreshing discovery while a phone wakes/re-advertises.
    $endpoints = @()
    $reachableEndpoints = @()
    $deadline = (Get-Date).AddSeconds(20)
    $poll = 0
    Write-Log 'Discovering phones and checking actual TCP reachability (maximum 20 seconds)...'
    do {
        $poll++
        $mdnsOutput = @(& $adb mdns services 2>&1)
        $found = @()
        foreach ($line in $mdnsOutput) {
            $serviceLine = [string]$line
            if ($serviceLine -notmatch '_adb-tls-connect\._tcp') { continue }
            $match = [regex]::Match($serviceLine, '(?<endpoint>(?:\d{1,3}\.){3}\d{1,3}:\d+)')
            if ($match.Success) { $found += $match.Groups['endpoint'].Value }
        }
        $endpoints = @($found | Sort-Object -Unique)
        if ($poll -eq 1 -or $endpoints.Count -gt 0) {
            foreach ($line in $mdnsOutput) { Write-Log "MDNS: $line" }
        }
        foreach ($endpoint in $endpoints) {
            if ($reachableEndpoints -contains $endpoint) { continue }
            Write-Log "Testing TCP reachability to $endpoint ..."
            if (Test-TcpEndpoint -Endpoint $endpoint) {
                Write-Log "TCP PASS: $endpoint accepts connections."
                $reachableEndpoints += $endpoint
            } else {
                Write-Log "TCP FAIL: $endpoint is not accepting TCP connections from this PC (stale advertisement, phone/network/firewall path, or Wireless Debugging listener unavailable)."
            }
        }
        if ($reachableEndpoints.Count -gt 0) { break }
        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $deadline)

    if ($reachableEndpoints.Count -eq 0) {
        if ($endpoints.Count -eq 0) {
            Write-Log 'ROOT CAUSE: No current ADB TLS endpoint was advertised by mDNS.'
        } else {
            Write-Log 'ROOT CAUSE: mDNS advertises a phone, but none of its advertised TCP ports is reachable from this PC. This is below scrcpy and cannot be repaired by changing scrcpy launch arguments.'
            Write-Log 'PC IPv4 configuration:'
            $ipConfig = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' })
            foreach ($ip in $ipConfig) { Write-Log ("PC IPv4: " + $ip.IPAddress + " / prefix " + $ip.PrefixLength + " / interface " + $ip.InterfaceAlias) }
            Write-Log 'Check that the phone is awake, Wireless Debugging is ON, both devices are on the same non-guest Wi-Fi, and the router does not isolate wireless clients.'
        }
    } else {
        foreach ($endpoint in $reachableEndpoints) {
            $connectedEndpoint = $false
            for ($attempt = 1; $attempt -le 3; $attempt++) {
                Write-Log "ADB TLS connect to $endpoint (attempt $attempt/3)..."
                $connectOutput = @(& $adb connect $endpoint 2>&1)
                foreach ($line in $connectOutput) { Write-Log ("ADB CONNECT " + $endpoint + ": " + $line) }
                if (($connectOutput -join ' ') -match '(?i)connected to|already connected to') {
                    $connectedEndpoint = $true
                    break
                }
                Start-Sleep -Seconds 2
            }
            if (-not $connectedEndpoint) {
                Write-Log "ADB could not connect to $endpoint after three attempts. Interactive Android pairing is required if this PC is no longer trusted by the phone."
                $paired = Invoke-WirelessPairingRecovery -AdbPath $adb -FailedEndpoint $endpoint
                if (-not $paired) {
                    Write-Log "RECOVERY NOT COMPLETED for $endpoint. The phone must authorize this PC using its on-screen six-digit pairing code."
                }
            }
        }
    }

    Start-Sleep -Seconds 2
    Write-Log 'Enumerating ADB devices after mDNS connection attempts...'
    $deviceLines = @(& $adb devices -l 2>&1)
    foreach ($line in $deviceLines) { Write-Log "ADB DEVICE: $line" }

    $connected = @()
    foreach ($line in $deviceLines) {
        $deviceLine = [string]$line
        if ($deviceLine -match '^\s*(\S+)\s+device\s+.*?\bmodel:(\S+)') {
            $connected += [pscustomobject]@{
                Serial = $Matches[1]
                Model = $Matches[2]
            }
        }
    }

    $targets = @(
        [pscustomobject]@{ Label = 'Moto G85'; Expected = 'moto g85 5G'; Window = 'Moto-G85' },
        [pscustomobject]@{ Label = 'Moto G54'; Expected = 'moto g54 5G'; Window = 'Moto-G54' }
    )

    $launchCount = 0
    foreach ($target in $targets) {
        $device = $connected | Where-Object { (Normalize-Model $_.Model) -eq (Normalize-Model $target.Expected) } | Select-Object -First 1
        if (-not $device) {
            Write-Log "NOT FOUND: $($target.Label) ($($target.Expected)) is not listed by ADB as an authorized 'device'."
            continue
        }

        Write-Log "FOUND: $($target.Label); serial=$($device.Serial); ADB model=$($device.Model)"
        $stateOutput = @(& $adb -s $device.Serial get-state 2>&1)
        foreach ($line in $stateOutput) { Write-Log "ADB STATE $($target.Label): $line" }
        if (($stateOutput -join ' ').Trim() -ne 'device') {
            Write-Log "ERROR: ADB state check failed for $($target.Label); scrcpy will not be started."
            continue
        }

        $stdoutPath = Join-Path $logDirectory "scrcpy-$($target.Window)-$stamp.stdout.log"
        $stderrPath = Join-Path $logDirectory "scrcpy-$($target.Window)-$stamp.stderr.log"
        Write-Log "Starting scrcpy for $($target.Label) (serial $($device.Serial))..."
        try {
            $process = Start-Process -FilePath $scrcpy -ArgumentList @('-s', $device.Serial) -PassThru -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
            Start-Sleep -Seconds 2
            $process.Refresh()
            if ($process.HasExited) {
                Write-Log "ERROR: scrcpy for $($target.Label) exited immediately; exit code=$($process.ExitCode)."
                if (Test-Path -LiteralPath $stderrPath) {
                    foreach ($line in (Get-Content -LiteralPath $stderrPath -ErrorAction SilentlyContinue)) { Write-Log "SCRCPY STDERR $($target.Label): $line" }
                }
                if (Test-Path -LiteralPath $stdoutPath) {
                    foreach ($line in (Get-Content -LiteralPath $stdoutPath -ErrorAction SilentlyContinue)) { Write-Log "SCRCPY STDOUT $($target.Label): $line" }
                }
            } else {
                Write-Log "SUCCESS: scrcpy remains running for $($target.Label); PID=$($process.Id)."
                $launchCount++
            }
        } catch {
            Write-Log "ERROR: Could not start scrcpy for $($target.Label): $($_.Exception.Message)"
        }
    }

    Write-Log "Finished. Number of scrcpy processes still running: $launchCount."
    Write-Log "Full diagnostic log: $logPath"
    if ($launchCount -eq 0) {
        Write-Log 'RESULT: No phone window was opened. Read this log; it identifies whether discovery, ADB authorization, or scrcpy startup failed.'
        exit 2
    }
    exit 0
}
catch {
    Write-Log "FATAL ERROR: $($_.Exception.Message)"
    Write-Log "Stack: $($_.ScriptStackTrace)"
    Write-Log "Full diagnostic log: $logPath"
    exit 1
}
) {
        Write-Log 'PAIRING ABORTED: pairing address was blank or not a valid IPv4:port.'
        return $false
    }
    $pairCode = Read-Host 'Six-digit pairing code shown on the phone (not written to the log)'
    if ($pairCode -notmatch '^\d{6}
try {
    Write-Log '============================================================'
    Write-Log 'SCRCPY launcher started. This run records diagnostics persistently.'
    Write-Log "Root: $Root"
    Write-Log "Computer: $env:COMPUTERNAME"
    Write-Log "User: $env:USERNAME"
    Write-Log "PowerShell: $($PSVersionTable.PSVersion)"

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

    if (-not $adb) { throw 'adb.exe was not found in the launcher folder, known install folders, or PATH.' }
    if (-not $scrcpy) { throw 'scrcpy.exe was not found in the launcher folder, known install folders, or PATH.' }
    Write-Log "ADB executable: $adb"
    Write-Log "scrcpy executable: $scrcpy"

    $adbVersion = @(& $adb version 2>&1)
    foreach ($line in $adbVersion) { Write-Log "ADB VERSION: $line" }

    Write-Log 'Starting ADB server...'
    $serverOutput = @(& $adb start-server 2>&1)
    foreach ($line in $serverOutput) { Write-Log "ADB SERVER: $line" }

    # mDNS is only discovery. Verify the advertised TCP endpoint before asking ADB
    # to connect, and keep refreshing discovery while a phone wakes/re-advertises.
    $endpoints = @()
    $reachableEndpoints = @()
    $deadline = (Get-Date).AddSeconds(20)
    $poll = 0
    Write-Log 'Discovering phones and checking actual TCP reachability (maximum 20 seconds)...'
    do {
        $poll++
        $mdnsOutput = @(& $adb mdns services 2>&1)
        $found = @()
        foreach ($line in $mdnsOutput) {
            $serviceLine = [string]$line
            if ($serviceLine -notmatch '_adb-tls-connect\._tcp') { continue }
            $match = [regex]::Match($serviceLine, '(?<endpoint>(?:\d{1,3}\.){3}\d{1,3}:\d+)')
            if ($match.Success) { $found += $match.Groups['endpoint'].Value }
        }
        $endpoints = @($found | Sort-Object -Unique)
        if ($poll -eq 1 -or $endpoints.Count -gt 0) {
            foreach ($line in $mdnsOutput) { Write-Log "MDNS: $line" }
        }
        foreach ($endpoint in $endpoints) {
            if ($reachableEndpoints -contains $endpoint) { continue }
            Write-Log "Testing TCP reachability to $endpoint ..."
            if (Test-TcpEndpoint -Endpoint $endpoint) {
                Write-Log "TCP PASS: $endpoint accepts connections."
                $reachableEndpoints += $endpoint
            } else {
                Write-Log "TCP FAIL: $endpoint is not accepting TCP connections from this PC (stale advertisement, phone/network/firewall path, or Wireless Debugging listener unavailable)."
            }
        }
        if ($reachableEndpoints.Count -gt 0) { break }
        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $deadline)

    if ($reachableEndpoints.Count -eq 0) {
        if ($endpoints.Count -eq 0) {
            Write-Log 'ROOT CAUSE: No current ADB TLS endpoint was advertised by mDNS.'
        } else {
            Write-Log 'ROOT CAUSE: mDNS advertises a phone, but none of its advertised TCP ports is reachable from this PC. This is below scrcpy and cannot be repaired by changing scrcpy launch arguments.'
            Write-Log 'PC IPv4 configuration:'
            $ipConfig = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' })
            foreach ($ip in $ipConfig) { Write-Log ("PC IPv4: " + $ip.IPAddress + " / prefix " + $ip.PrefixLength + " / interface " + $ip.InterfaceAlias) }
            Write-Log 'Check that the phone is awake, Wireless Debugging is ON, both devices are on the same non-guest Wi-Fi, and the router does not isolate wireless clients.'
        }
    } else {
        foreach ($endpoint in $reachableEndpoints) {
            $connectedEndpoint = $false
            for ($attempt = 1; $attempt -le 3; $attempt++) {
                Write-Log "ADB TLS connect to $endpoint (attempt $attempt/3)..."
                $connectOutput = @(& $adb connect $endpoint 2>&1)
                foreach ($line in $connectOutput) { Write-Log ("ADB CONNECT " + $endpoint + ": " + $line) }
                if (($connectOutput -join ' ') -match '(?i)connected to|already connected to') {
                    $connectedEndpoint = $true
                    break
                }
                Start-Sleep -Seconds 2
            }
            if (-not $connectedEndpoint) {
                Write-Log "ROOT CAUSE: TCP is reachable at $endpoint, but ADB TLS authentication/handshake failed. Check the PC entry under Android Wireless Debugging > Paired devices; do not delete ADB keys automatically."
            }
        }
    }

    Start-Sleep -Seconds 2
    Write-Log 'Enumerating ADB devices after mDNS connection attempts...'
    $deviceLines = @(& $adb devices -l 2>&1)
    foreach ($line in $deviceLines) { Write-Log "ADB DEVICE: $line" }

    $connected = @()
    foreach ($line in $deviceLines) {
        $deviceLine = [string]$line
        if ($deviceLine -match '^\s*(\S+)\s+device\s+.*?\bmodel:(\S+)') {
            $connected += [pscustomobject]@{
                Serial = $Matches[1]
                Model = $Matches[2]
            }
        }
    }

    $targets = @(
        [pscustomobject]@{ Label = 'Moto G85'; Expected = 'moto g85 5G'; Window = 'Moto-G85' },
        [pscustomobject]@{ Label = 'Moto G54'; Expected = 'moto g54 5G'; Window = 'Moto-G54' }
    )

    $launchCount = 0
    foreach ($target in $targets) {
        $device = $connected | Where-Object { (Normalize-Model $_.Model) -eq (Normalize-Model $target.Expected) } | Select-Object -First 1
        if (-not $device) {
            Write-Log "NOT FOUND: $($target.Label) ($($target.Expected)) is not listed by ADB as an authorized 'device'."
            continue
        }

        Write-Log "FOUND: $($target.Label); serial=$($device.Serial); ADB model=$($device.Model)"
        $stateOutput = @(& $adb -s $device.Serial get-state 2>&1)
        foreach ($line in $stateOutput) { Write-Log "ADB STATE $($target.Label): $line" }
        if (($stateOutput -join ' ').Trim() -ne 'device') {
            Write-Log "ERROR: ADB state check failed for $($target.Label); scrcpy will not be started."
            continue
        }

        $stdoutPath = Join-Path $logDirectory "scrcpy-$($target.Window)-$stamp.stdout.log"
        $stderrPath = Join-Path $logDirectory "scrcpy-$($target.Window)-$stamp.stderr.log"
        Write-Log "Starting scrcpy for $($target.Label) (serial $($device.Serial))..."
        try {
            $process = Start-Process -FilePath $scrcpy -ArgumentList @('-s', $device.Serial) -PassThru -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
            Start-Sleep -Seconds 2
            $process.Refresh()
            if ($process.HasExited) {
                Write-Log "ERROR: scrcpy for $($target.Label) exited immediately; exit code=$($process.ExitCode)."
                if (Test-Path -LiteralPath $stderrPath) {
                    foreach ($line in (Get-Content -LiteralPath $stderrPath -ErrorAction SilentlyContinue)) { Write-Log "SCRCPY STDERR $($target.Label): $line" }
                }
                if (Test-Path -LiteralPath $stdoutPath) {
                    foreach ($line in (Get-Content -LiteralPath $stdoutPath -ErrorAction SilentlyContinue)) { Write-Log "SCRCPY STDOUT $($target.Label): $line" }
                }
            } else {
                Write-Log "SUCCESS: scrcpy remains running for $($target.Label); PID=$($process.Id)."
                $launchCount++
            }
        } catch {
            Write-Log "ERROR: Could not start scrcpy for $($target.Label): $($_.Exception.Message)"
        }
    }

    Write-Log "Finished. Number of scrcpy processes still running: $launchCount."
    Write-Log "Full diagnostic log: $logPath"
    if ($launchCount -eq 0) {
        Write-Log 'RESULT: No phone window was opened. Read this log; it identifies whether discovery, ADB authorization, or scrcpy startup failed.'
        exit 2
    }
    exit 0
}
catch {
    Write-Log "FATAL ERROR: $($_.Exception.Message)"
    Write-Log "Stack: $($_.ScriptStackTrace)"
    Write-Log "Full diagnostic log: $logPath"
    exit 1
}
) {
        Write-Log 'PAIRING ABORTED: pairing code must contain exactly six digits.'
        return $false
    }
    Write-Log "Starting interactive Android pairing against $pairAddress (pairing code is intentionally not logged)..."
    $pairOutput = @(& $AdbPath pair $pairAddress $pairCode 2>&1)
    $pairExit = $LASTEXITCODE
    $pairCode = $null
    foreach ($line in $pairOutput) { Write-Log ("ADB PAIR: " + $line) }
    if ($pairExit -ne 0 -or ($pairOutput -join ' ') -notmatch '(?i)successfully paired') {
        Write-Log "PAIRING FAILED (exit code $pairExit). No ADB key files were deleted or overwritten."
        return $false
    }

    Write-Log 'PAIRING SUCCESSFUL. Refreshing mDNS connection endpoint...'
    Start-Sleep -Seconds 2
    $currentEndpoints = @()
    for ($i = 1; $i -le 8; $i++) {
        $services = @(& $AdbPath mdns services 2>&1)
        foreach ($line in $services) {
            $s = [string]$line
            if ($s -match '_adb-tls-connect\._tcp') {
                $m = [regex]::Match($s, '(?<endpoint>(?:\d{1,3}\.){3}\d{1,3}:\d+)')
                if ($m.Success) { $currentEndpoints += $m.Groups['endpoint'].Value }
            }
        }
        $currentEndpoints = @($currentEndpoints | Sort-Object -Unique)
        if ($currentEndpoints.Count -gt 0) { break }
        Start-Sleep -Seconds 1
    }
    if ($currentEndpoints.Count -eq 0) { $currentEndpoints = @($FailedEndpoint) }
    foreach ($ep in $currentEndpoints) {
        Write-Log "Retrying ADB wireless connection to $ep after successful pairing..."
        $out = @(& $AdbPath connect $ep 2>&1)
        foreach ($line in $out) { Write-Log ("ADB CONNECT AFTER PAIR " + $ep + ": " + $line) }
    }
    return $true
}

try {
    Write-Log '============================================================'
    Write-Log 'SCRCPY launcher started. This run records diagnostics persistently.'
    Write-Log "Root: $Root"
    Write-Log "Computer: $env:COMPUTERNAME"
    Write-Log "User: $env:USERNAME"
    Write-Log "PowerShell: $($PSVersionTable.PSVersion)"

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

    if (-not $adb) { throw 'adb.exe was not found in the launcher folder, known install folders, or PATH.' }
    if (-not $scrcpy) { throw 'scrcpy.exe was not found in the launcher folder, known install folders, or PATH.' }
    Write-Log "ADB executable: $adb"
    Write-Log "scrcpy executable: $scrcpy"

    $adbVersion = @(& $adb version 2>&1)
    foreach ($line in $adbVersion) { Write-Log "ADB VERSION: $line" }

    Write-Log 'Starting ADB server...'
    $serverOutput = @(& $adb start-server 2>&1)
    foreach ($line in $serverOutput) { Write-Log "ADB SERVER: $line" }

    # mDNS is only discovery. Verify the advertised TCP endpoint before asking ADB
    # to connect, and keep refreshing discovery while a phone wakes/re-advertises.
    $endpoints = @()
    $reachableEndpoints = @()
    $deadline = (Get-Date).AddSeconds(20)
    $poll = 0
    Write-Log 'Discovering phones and checking actual TCP reachability (maximum 20 seconds)...'
    do {
        $poll++
        $mdnsOutput = @(& $adb mdns services 2>&1)
        $found = @()
        foreach ($line in $mdnsOutput) {
            $serviceLine = [string]$line
            if ($serviceLine -notmatch '_adb-tls-connect\._tcp') { continue }
            $match = [regex]::Match($serviceLine, '(?<endpoint>(?:\d{1,3}\.){3}\d{1,3}:\d+)')
            if ($match.Success) { $found += $match.Groups['endpoint'].Value }
        }
        $endpoints = @($found | Sort-Object -Unique)
        if ($poll -eq 1 -or $endpoints.Count -gt 0) {
            foreach ($line in $mdnsOutput) { Write-Log "MDNS: $line" }
        }
        foreach ($endpoint in $endpoints) {
            if ($reachableEndpoints -contains $endpoint) { continue }
            Write-Log "Testing TCP reachability to $endpoint ..."
            if (Test-TcpEndpoint -Endpoint $endpoint) {
                Write-Log "TCP PASS: $endpoint accepts connections."
                $reachableEndpoints += $endpoint
            } else {
                Write-Log "TCP FAIL: $endpoint is not accepting TCP connections from this PC (stale advertisement, phone/network/firewall path, or Wireless Debugging listener unavailable)."
            }
        }
        if ($reachableEndpoints.Count -gt 0) { break }
        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $deadline)

    if ($reachableEndpoints.Count -eq 0) {
        if ($endpoints.Count -eq 0) {
            Write-Log 'ROOT CAUSE: No current ADB TLS endpoint was advertised by mDNS.'
        } else {
            Write-Log 'ROOT CAUSE: mDNS advertises a phone, but none of its advertised TCP ports is reachable from this PC. This is below scrcpy and cannot be repaired by changing scrcpy launch arguments.'
            Write-Log 'PC IPv4 configuration:'
            $ipConfig = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' })
            foreach ($ip in $ipConfig) { Write-Log ("PC IPv4: " + $ip.IPAddress + " / prefix " + $ip.PrefixLength + " / interface " + $ip.InterfaceAlias) }
            Write-Log 'Check that the phone is awake, Wireless Debugging is ON, both devices are on the same non-guest Wi-Fi, and the router does not isolate wireless clients.'
        }
    } else {
        foreach ($endpoint in $reachableEndpoints) {
            $connectedEndpoint = $false
            for ($attempt = 1; $attempt -le 3; $attempt++) {
                Write-Log "ADB TLS connect to $endpoint (attempt $attempt/3)..."
                $connectOutput = @(& $adb connect $endpoint 2>&1)
                foreach ($line in $connectOutput) { Write-Log ("ADB CONNECT " + $endpoint + ": " + $line) }
                if (($connectOutput -join ' ') -match '(?i)connected to|already connected to') {
                    $connectedEndpoint = $true
                    break
                }
                Start-Sleep -Seconds 2
            }
            if (-not $connectedEndpoint) {
                Write-Log "ROOT CAUSE: TCP is reachable at $endpoint, but ADB TLS authentication/handshake failed. Check the PC entry under Android Wireless Debugging > Paired devices; do not delete ADB keys automatically."
            }
        }
    }

    Start-Sleep -Seconds 2
    Write-Log 'Enumerating ADB devices after mDNS connection attempts...'
    $deviceLines = @(& $adb devices -l 2>&1)
    foreach ($line in $deviceLines) { Write-Log "ADB DEVICE: $line" }

    $connected = @()
    foreach ($line in $deviceLines) {
        $deviceLine = [string]$line
        if ($deviceLine -match '^\s*(\S+)\s+device\s+.*?\bmodel:(\S+)') {
            $connected += [pscustomobject]@{
                Serial = $Matches[1]
                Model = $Matches[2]
            }
        }
    }

    $targets = @(
        [pscustomobject]@{ Label = 'Moto G85'; Expected = 'moto g85 5G'; Window = 'Moto-G85' },
        [pscustomobject]@{ Label = 'Moto G54'; Expected = 'moto g54 5G'; Window = 'Moto-G54' }
    )

    $launchCount = 0
    foreach ($target in $targets) {
        $device = $connected | Where-Object { (Normalize-Model $_.Model) -eq (Normalize-Model $target.Expected) } | Select-Object -First 1
        if (-not $device) {
            Write-Log "NOT FOUND: $($target.Label) ($($target.Expected)) is not listed by ADB as an authorized 'device'."
            continue
        }

        Write-Log "FOUND: $($target.Label); serial=$($device.Serial); ADB model=$($device.Model)"
        $stateOutput = @(& $adb -s $device.Serial get-state 2>&1)
        foreach ($line in $stateOutput) { Write-Log "ADB STATE $($target.Label): $line" }
        if (($stateOutput -join ' ').Trim() -ne 'device') {
            Write-Log "ERROR: ADB state check failed for $($target.Label); scrcpy will not be started."
            continue
        }

        $stdoutPath = Join-Path $logDirectory "scrcpy-$($target.Window)-$stamp.stdout.log"
        $stderrPath = Join-Path $logDirectory "scrcpy-$($target.Window)-$stamp.stderr.log"
        Write-Log "Starting scrcpy for $($target.Label) (serial $($device.Serial))..."
        try {
            $process = Start-Process -FilePath $scrcpy -ArgumentList @('-s', $device.Serial) -PassThru -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
            Start-Sleep -Seconds 2
            $process.Refresh()
            if ($process.HasExited) {
                Write-Log "ERROR: scrcpy for $($target.Label) exited immediately; exit code=$($process.ExitCode)."
                if (Test-Path -LiteralPath $stderrPath) {
                    foreach ($line in (Get-Content -LiteralPath $stderrPath -ErrorAction SilentlyContinue)) { Write-Log "SCRCPY STDERR $($target.Label): $line" }
                }
                if (Test-Path -LiteralPath $stdoutPath) {
                    foreach ($line in (Get-Content -LiteralPath $stdoutPath -ErrorAction SilentlyContinue)) { Write-Log "SCRCPY STDOUT $($target.Label): $line" }
                }
            } else {
                Write-Log "SUCCESS: scrcpy remains running for $($target.Label); PID=$($process.Id)."
                $launchCount++
            }
        } catch {
            Write-Log "ERROR: Could not start scrcpy for $($target.Label): $($_.Exception.Message)"
        }
    }

    Write-Log "Finished. Number of scrcpy processes still running: $launchCount."
    Write-Log "Full diagnostic log: $logPath"
    if ($launchCount -eq 0) {
        Write-Log 'RESULT: No phone window was opened. Read this log; it identifies whether discovery, ADB authorization, or scrcpy startup failed.'
        exit 2
    }
    exit 0
}
catch {
    Write-Log "FATAL ERROR: $($_.Exception.Message)"
    Write-Log "Stack: $($_.ScriptStackTrace)"
    Write-Log "Full diagnostic log: $logPath"
    exit 1
}
