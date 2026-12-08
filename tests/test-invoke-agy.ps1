$ErrorActionPreference = 'Stop'

$wrapper = Join-Path (Split-Path -Parent $PSScriptRoot) 'skills/agy-subagent/scripts/invoke-agy.ps1'
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('collab-agy-' + [guid]::NewGuid().ToString('N'))
$mock = Join-Path $testDir 'mock agy.exe'
$promptFile = Join-Path $testDir 'prompt.txt'
$outFile = Join-Path $testDir 'result.txt'
$pidFile = Join-Path $testDir 'mock-processes.txt'
$utf8 = [Text.UTF8Encoding]::new($false)

function Invoke-Wrapper {
    param([string]$Prompt, [string]$Timeout = '5s', [string]$AddDir, [string]$Mode = '')

    [IO.File]::WriteAllText($promptFile, $Prompt, $utf8)
    $arguments = @('-ExePath', $mock, '-PromptFile', $promptFile,
                   '-WorkDir', $testDir, '-Timeout', $Timeout, '-OutFile', $outFile)
    if ($Mode) { $arguments += @('-Mode', $Mode) }
    if ($AddDir) { $arguments += @('-AddDir', $AddDir) }

    # Expected failures write to native stderr. Capture it and check the exit code separately.
    $ErrorActionPreference = 'Continue'
    $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $wrapper @arguments 2>&1
    [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $output -join [Environment]::NewLine }
}

function Assert-Rejected {
    param($Result, [int]$ExitCode, [string]$Message, [string]$Case)

    if ($Result.ExitCode -ne $ExitCode -or $Result.Output -notlike "*$Message*") {
        throw "$($Case): expected exit $ExitCode and diagnostic '$Message', got exit $($Result.ExitCode)."
    }
    if (Test-Path -LiteralPath $outFile) { throw "$($Case): the wrapper created OutFile." }
    Write-Host "PASS $Case (exit $ExitCode, no OutFile)"
}

try {
    New-Item -ItemType Directory -Path $testDir | Out-Null

    # Compile a command-line mock with Windows PowerShell's built-in .NET compiler.
    # Main receives argv directly, without another shell parsing the wrapper's arguments.
    Add-Type -OutputAssembly $mock -OutputType ConsoleApplication -TypeDefinition @'
using System;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Threading;

internal static class MockAgy
{
    public static int Main(string[] args)
    {
        if (args.Length == 1 && args[0] == "--sleep")
        {
            Thread.Sleep(90000);
            return 0;
        }

        int promptIndex = Array.IndexOf(args, "-p");
        if (promptIndex < 0 || promptIndex + 2 != args.Length)
            return 2;

        Console.OutputEncoding = new UTF8Encoding(false);
        string prompt = args[promptIndex + 1];
        switch (prompt)
        {
            case "dump-args":
                Console.Write(string.Join("\n", args));
                break;
            case "empty":
                break;
            case "whitespace":
                Console.Write(" \t\r\n ");
                break;
            case "sentinel":
                Console.WriteLine("jetski: no output produced");
                break;
            case "timeout":
                using (var parent = Process.GetCurrentProcess())
                using (var child = Process.Start(new ProcessStartInfo(parent.MainModule.FileName, "--sleep")
                {
                    UseShellExecute = false
                }))
                {
                    File.WriteAllLines("mock-processes.txt", new[] { parent.Id.ToString(), child.Id.ToString() });
                    Thread.Sleep(90000);
                }
                break;
            default:
                Console.Write(prompt);
                break;
        }
        return 0;
    }
}
'@

    Assert-Rejected (Invoke-Wrapper -Prompt 'echo' -Timeout 'invalid') 1 'Invalid -Timeout format' 'invalid Timeout'
    Assert-Rejected (Invoke-Wrapper -Prompt 'echo' -AddDir (Join-Path $testDir 'missing directory')) 1 'AddDir not found' 'missing AddDir'

    # Use code points so that Windows PowerShell can read this script without a BOM.
    $complex = ('two words "quoted" {0}{1} before\\"quote tail\' -f [char]0x4E2D, [char]0x6587) + [Environment]::NewLine + 'last line \\'
    $result = Invoke-Wrapper -Prompt $complex
    if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $outFile -PathType Leaf)) {
        throw "complex argument: expected exit 0 and OutFile, got exit $($result.ExitCode)."
    }
    if (-not [string]::Equals([IO.File]::ReadAllText($outFile, $utf8), $complex, [StringComparison]::Ordinal)) {
        throw 'complex argument: the mock did not receive the exact prompt.'
    }
    Write-Host 'PASS exact argument round trip (quotes, spaces, Unicode, backslashes, CRLF)'
    Remove-Item -LiteralPath $outFile

    $result = Invoke-Wrapper -Prompt 'dump-args'
    if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $outFile -PathType Leaf)) {
        throw "default Mode: expected exit 0 and OutFile, got exit $($result.ExitCode)."
    }
    $defaultArgv = ([IO.File]::ReadAllText($outFile, $utf8) -split "`n")
    $modeIdx = [Array]::IndexOf($defaultArgv, '--mode')
    if ($modeIdx -lt 0 -or ($modeIdx + 1) -ge $defaultArgv.Count -or $defaultArgv[$modeIdx + 1] -ne 'plan') {
        throw "default Mode: expected --mode plan in argv, got: $($defaultArgv -join ' ')"
    }
    Write-Host 'PASS default Mode passes --mode plan'
    Remove-Item -LiteralPath $outFile

    $result = Invoke-Wrapper -Prompt 'dump-args' -Mode 'cli-default'
    if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $outFile -PathType Leaf)) {
        throw "cli-default Mode: expected exit 0 and OutFile, got exit $($result.ExitCode)."
    }
    $cliDefaultArgv = ([IO.File]::ReadAllText($outFile, $utf8) -split "`n")
    if ($cliDefaultArgv -contains '--mode' -or $cliDefaultArgv -contains 'cli-default') {
        throw "cli-default Mode: expected --mode omitted, got: $($cliDefaultArgv -join ' ')"
    }
    if (-not ($cliDefaultArgv -contains '--output-format') -or -not ($cliDefaultArgv -contains '--print-timeout') -or -not ($cliDefaultArgv -contains '-p')) {
        throw "cli-default Mode: missing expected standard flags in argv: $($cliDefaultArgv -join ' ')"
    }
    Write-Host 'PASS cli-default Mode omits --mode and preserves other flags'
    Remove-Item -LiteralPath $outFile

    foreach ($case in @('empty', 'whitespace', 'sentinel')) {
        Assert-Rejected (Invoke-Wrapper -Prompt $case) 1 'without usable output' "$case output"
    }

    Write-Host 'Running hard timeout case (about 31 seconds)...'
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $result = Invoke-Wrapper -Prompt 'timeout' -Timeout '1s'
    $timer.Stop()
    Assert-Rejected $result 124 'timed out after hard process limit' 'hard timeout'

    $elapsed = $timer.Elapsed.TotalSeconds
    if ($elapsed -lt 30 -or $elapsed -ge 60) {
        throw ('hard timeout: expected the wrapper to return near 31s, before the mock can exit on its own. Elapsed: {0:F1}s.' -f $elapsed)
    }
    if (-not (Test-Path -LiteralPath $pidFile -PathType Leaf)) { throw 'hard timeout: the mock did not record a process tree.' }
    $mockPids = [int[]](Get-Content -LiteralPath $pidFile)
    if ($mockPids.Count -ne 2 -or $mockPids[0] -eq $mockPids[1]) { throw 'hard timeout: expected distinct parent and child PIDs.' }
    foreach ($process in (Get-Process -Id $mockPids -ErrorAction SilentlyContinue)) {
        if (-not $process.WaitForExit(2000)) { throw "hard timeout: mock process $($process.Id) is still running." }
    }
    Write-Host ('PASS mock parent and child exited ({0:F1}s elapsed)' -f $elapsed)
} finally {
    if (Test-Path -LiteralPath $pidFile -PathType Leaf) {
        foreach ($process in (Get-Process -Id ([int[]](Get-Content -LiteralPath $pidFile)) -ErrorAction SilentlyContinue)) {
            if ($process.Path -eq $mock) {
                $process.Kill()
                $process.WaitForExit()
            }
        }
    }
    if (Test-Path -LiteralPath $testDir -PathType Container) {
        foreach ($file in @($mock, $promptFile, $outFile, $pidFile)) { [IO.File]::Delete($file) }
        [IO.Directory]::Delete($testDir)
    }
}

Write-Host 'PASS 9 cases, temporary fixtures removed.'
