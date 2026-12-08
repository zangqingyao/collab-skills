param(
    [string]$PromptFile = "",
    [string]$Prompt = "",
    [string]$WorkDir = "",
    [ValidateSet("plan", "accept-edits", "auto", "cli-default")]
    [string]$Mode = "plan",
    [string]$Model = "",
    [string]$Effort = "",
    [ValidateSet("text", "json")]
    [string]$OutputFormat = "text",
    [string]$Timeout = "180s",
    [switch]$Sandbox,
    [string[]]$AddDir = @(),
    [string]$OutFile = "",
    [string]$ExePath = ""
)

$ErrorActionPreference = "Stop"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
try { [Console]::OutputEncoding = $utf8NoBom } catch {}

function Format-Win32Arg {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Value)
    $escaped = ($Value -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1'
    return '"' + $escaped + '"'
}

function Resolve-CallerPath {
    param([Parameter(Mandatory = $true)][string]$PathValue)
    if ([System.IO.Path]::IsPathRooted($PathValue)) {
        return [System.IO.Path]::GetFullPath($PathValue)
    }
    return [System.IO.Path]::GetFullPath((Join-Path $PWD.Path $PathValue))
}

function Resolve-AgyExecutable {
    param([string]$ExplicitPath)
    if ($ExplicitPath) {
        $resolved = Resolve-CallerPath $ExplicitPath
        if (-not (Test-Path -LiteralPath $resolved -PathType Leaf)) {
            throw "Executable not found: $resolved"
        }
        return $resolved
    }
    if ($env:AGY_EXE) {
        $resolvedEnv = Resolve-CallerPath $env:AGY_EXE
        if (-not (Test-Path -LiteralPath $resolvedEnv -PathType Leaf)) {
            throw "AGY_EXE not found: $resolvedEnv"
        }
        return $resolvedEnv
    }
    foreach ($candidate in @("agy.exe", "agy")) {
        $cmd = Get-Command $candidate -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source -and (Test-Path -LiteralPath $cmd.Source -PathType Leaf)) {
            return $cmd.Source
        }
    }
    throw "agy executable not found. Add agy to PATH, set AGY_EXE, or pass -ExePath <path>."
}

function ConvertTo-HardTimeoutMs {
    param([string]$TimeoutSpec)
    if ([string]::IsNullOrWhiteSpace($TimeoutSpec)) {
        throw "Invalid -Timeout: empty value. Use formats like 180s, 3m, or 0s."
    }
    $t = $TimeoutSpec.Trim().ToLowerInvariant()
    if ($t -eq "0" -or $t -eq "0s" -or $t -eq "0m" -or $t -eq "0h") { return -1 }
    if ($t -match '^(\d+)([smh]?)$') {
        $n = [int]$Matches[1]
        if ($n -le 0) { return -1 }
        $unit = $Matches[2]
        $sec = switch ($unit) {
            "m" { $n * 60 }
            "h" { $n * 3600 }
            default { $n }
        }
        return ($sec + 30) * 1000
    }
    throw "Invalid -Timeout format: '$TimeoutSpec'. Expected formats like 180s, 3m, 1h, or 0s."
}

try {
    # Prepend missing User PATH entries so older host processes (e.g. long-running Desktop Commander) see newly installed CLIs
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($userPath) {
        $currentParts = ($env:Path -split ";") | Where-Object { $_ -ne "" }
        $missing = ($userPath -split ";") | Where-Object { $_ -ne "" -and ($currentParts -notcontains $_) }
        if ($missing.Count -gt 0) {
            $env:Path = ($missing -join ";") + ";" + $env:Path
        }
    }

    $agyExe = Resolve-AgyExecutable $ExePath

    $resolvedWorkDir = $PWD.Path
    if ($WorkDir) {
        $resolvedWorkDir = Resolve-CallerPath $WorkDir
        if (-not (Test-Path -LiteralPath $resolvedWorkDir -PathType Container)) {
            throw "WorkDir not found: $resolvedWorkDir"
        }
    }

    $resolvedOutFile = ""
    if ($OutFile) {
        $resolvedOutFile = Resolve-CallerPath $OutFile
        $outParent = [System.IO.Path]::GetDirectoryName($resolvedOutFile)
        if (-not $outParent -or -not (Test-Path -LiteralPath $outParent -PathType Container)) {
            throw "OutFile parent directory does not exist: $outParent"
        }
    }

    $promptText = ""
    if ($PromptFile) {
        $resolvedPromptFile = Resolve-CallerPath $PromptFile
        if (-not (Test-Path -LiteralPath $resolvedPromptFile -PathType Leaf)) {
            throw "PromptFile not found: $resolvedPromptFile"
        }
        $promptText = [System.IO.File]::ReadAllText($resolvedPromptFile, $utf8NoBom)
    } elseif ($Prompt) {
        $promptText = $Prompt
    } else {
        throw "Provide either -PromptFile <path> or -Prompt <text>."
    }

    if ([string]::IsNullOrWhiteSpace($promptText)) {
        throw "Prompt content is empty."
    }

    $hardTimeoutMs = ConvertTo-HardTimeoutMs $Timeout

    $argList = New-Object System.Collections.Generic.List[string]
    if ($Mode -ne "cli-default") {
        $argList.Add("--mode")
        $argList.Add($Mode)
    }
    foreach ($item in @("--output-format", $OutputFormat, "--print-timeout", $Timeout)) {
        $argList.Add($item)
    }
    if ($Sandbox) { $argList.Add("--sandbox") }
    if ($Model) { $argList.Add("--model"); $argList.Add($Model) }
    if ($Effort) { $argList.Add("--effort"); $argList.Add($Effort) }

    foreach ($rawEntry in $AddDir) {
        if (-not $rawEntry) { continue }
        foreach ($dirItem in ($rawEntry -split ";")) {
            $trimmed = $dirItem.Trim()
            if ($trimmed) {
                $resolvedAddDir = Resolve-CallerPath $trimmed
                if (-not (Test-Path -LiteralPath $resolvedAddDir -PathType Container)) {
                    throw "AddDir not found: $resolvedAddDir"
                }
                $argList.Add("--add-dir")
                $argList.Add($resolvedAddDir)
            }
        }
    }
    $argList.Add("-p")
    $argList.Add($promptText)

    $formattedArgs = ($argList | ForEach-Object { Format-Win32Arg $_ }) -join " "
    if (($agyExe.Length + $formattedArgs.Length + 4) -gt 32000) {
        throw "Formatted command line exceeds safe Windows length limit (~32 KB). Put bulky context in a file and instruct agy to read it."
    }

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $agyExe
    $psi.Arguments = $formattedArgs
    $psi.WorkingDirectory = $resolvedWorkDir
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = $utf8NoBom
    $psi.StandardErrorEncoding = $utf8NoBom

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    if (-not $proc.Start()) {
        throw "Failed to start process: $agyExe"
    }
    $proc.StandardInput.Close()

    $stdoutTask = $proc.StandardOutput.ReadToEndAsync()
    $stderrTask = $proc.StandardError.ReadToEndAsync()

    if ($hardTimeoutMs -gt 0) {
        if (-not $proc.WaitForExit($hardTimeoutMs)) {
            $procId = $proc.Id
            try {
                & taskkill.exe /PID $procId /T /F 2>$null | Out-Null
            } catch {}
            try {
                if (-not $proc.HasExited) { $proc.Kill() }
            } catch {}
            $proc.Dispose()
            [Console]::Error.WriteLine("agy timed out after hard process limit ($($hardTimeoutMs / 1000)s; --print-timeout was $Timeout).")
            exit 124
        }
        $proc.WaitForExit()
    } else {
        $proc.WaitForExit()
    }

    $stdout = $stdoutTask.GetAwaiter().GetResult()
    $stderr = $stderrTask.GetAwaiter().GetResult()
    $ec = $proc.ExitCode
    $proc.Dispose()

    if ($stderr) {
        [Console]::Error.Write($stderr)
    }

    $cleanOut = $stdout.Trim()
    if ($ec -ne 0) {
        if ($cleanOut) { Write-Output $cleanOut }
        exit $ec
    }

    if ([string]::IsNullOrWhiteSpace($cleanOut) -or ($cleanOut -match '^jetski:\s*no output produced')) {
        $detail = if ($cleanOut) { " ($cleanOut)" } else { "" }
        [Console]::Error.WriteLine("agy exited 0 without usable output$detail. In headless mode, reading files outside WorkDir is auto-denied; pass external directories via -AddDir or inline the content.")
        exit 1
    }

    if ($resolvedOutFile) {
        [System.IO.File]::WriteAllText($resolvedOutFile, $cleanOut, $utf8NoBom)
    }
    Write-Output $cleanOut
    exit 0
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
