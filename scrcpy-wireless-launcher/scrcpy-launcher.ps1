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

    # mDNS advertisements are asynchronous after the ADB server starts.
    # Poll instead of reading once (the old implementation often ran too early).
    $endpoints = @()
    $deadline = (Get-Date).AddSeconds(15)
    $poll = 0
    do {
        $poll++
        $mdnsOutput = @(& $adb mdns services 2>&1)
        if ($poll -eq 1) { Write-Log 'Polling ADB mDNS for current wireless-debugging endpoints (maximum 15 seconds)...' }
        foreach ($line in $mdnsOutput) { if ($poll -eq 1) { Write-Log "MDNS: $line" } }
        $found = @()
        foreach ($line in $mdnsOutput) {
            $serviceLine = [string]$line
            if ($serviceLine -notmatch '_adb-tls-connect\._tcp') { continue }
            $match = [regex]::Match($serviceLine, '(?<endpoint>(?:\d{1,3}\.){3}\d{1,3}:\d+)')
            if ($match.Success) { $found += $match.Groups['endpoint'].Value }
        }
        $endpoints = @($found | Sort-Object -Unique)
        if ($endpoints.Count -gt 0) { break }
        Start-Sleep -Seconds 1
    } while ((Get-Date) -lt $deadline)

    if ($endpoints.Count -eq 0) {
        Write-Log 'ERROR: ADB mDNS did not advertise any IPv4 _adb-tls-connect._tcp endpoint within 15 seconds.'
    } else {
        foreach ($endpoint in $endpoints) {
            $connectedEndpoint = $false
            for ($attempt = 1; $attempt -le 3; $attempt++) {
                Write-Log "Connecting to advertised ADB TLS endpoint $endpoint (attempt $attempt/3)..."
                $connectOutput = @(& $adb connect $endpoint 2>&1)
                foreach ($line in $connectOutput) { Write-Log ("ADB CONNECT " + $endpoint + ": " + $line) }
                if (($connectOutput -join ' ') -match '(?i)connected to|already connected to') {
                    $connectedEndpoint = $true
                    break
                }
                Start-Sleep -Seconds 2
            }
            if (-not $connectedEndpoint) {
                Write-Log "ERROR: ADB could not establish a connection to $endpoint after three attempts."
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
