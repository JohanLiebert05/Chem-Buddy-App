param(
    [switch]$RequireBackend
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

$nodeCmd = Get-Command node -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1
if (-not $nodeCmd) {
    $fallbackNode = Join-Path $env:USERPROFILE '.local\node\node.exe'
    if (Test-Path $fallbackNode) {
        $nodeCmd = $fallbackNode
    } else {
        throw 'Node.js 22+ is required to run tool/run_all_tests.mjs.'
    }
}

$runner = Join-Path $PSScriptRoot 'run_all_tests.mjs'
Push-Location $repoRoot
try {
    if ($RequireBackend) {
        & $nodeCmd $runner --require-backend
    } else {
        & $nodeCmd $runner
    }
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
