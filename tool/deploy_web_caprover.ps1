[CmdletBinding()]
param(
    [string]$Machine = "captain-01",
    [string]$AppName = "mlotools",
    [switch]$SkipBuild,
    [switch]$NoPub
)

$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Push-Location $repoRoot
try {
    if (-not $SkipBuild) {
        Write-Host "==> Building Flutter Web (release)..."
        if ($NoPub) {
            flutter build web --release --no-pub
        } else {
            flutter build web --release
        }
        if ($LASTEXITCODE -ne 0) {
            throw "flutter build web failed with exit code $LASTEXITCODE"
        }
    }

    $webOut = Join-Path $repoRoot "build\web"
    if (-not (Test-Path (Join-Path $webOut "index.html"))) {
        throw "Web build output not found at $webOut"
    }

    $capDir = Join-Path $repoRoot "deploy\caprover"
    $stageDir = Join-Path $env:TEMP ("mlo_caprover_stage_" + [guid]::NewGuid().ToString("N"))
    # CapRover CLI prepends process.cwd() to --tarFile on Windows, so keep tarFile relative to repoRoot.
    $tarFileName = ".caprover_deploy_" + [guid]::NewGuid().ToString("N") + ".tar"
    $tarPath = Join-Path $repoRoot $tarFileName

    try {
        New-Item -ItemType Directory -Force -Path $stageDir | Out-Null
        Copy-Item (Join-Path $capDir "captain-definition") $stageDir
        Copy-Item (Join-Path $capDir "Dockerfile") $stageDir
        Copy-Item (Join-Path $capDir "nginx.conf") $stageDir
        Copy-Item $webOut (Join-Path $stageDir "web") -Recurse

        $stagedWeb = Join-Path $stageDir "web"
        $stagedCanvasKit = Join-Path $stagedWeb "canvaskit"
        if (Test-Path $stagedCanvasKit) {
            Get-ChildItem -Path $stagedCanvasKit -Recurse -Filter "*.symbols" | Remove-Item -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path (Join-Path $stagedWeb "main.dart.wasm"))) {
                Get-ChildItem -Path $stagedCanvasKit -Recurse -Filter "skwasm*" | Remove-Item -Force -ErrorAction SilentlyContinue
            }
        }

        Write-Host "==> Packaging CapRover tarball (gzip)..."
        tar.exe -czf $tarPath -C $stageDir .
        if ($LASTEXITCODE -ne 0) {
            throw "tar.exe failed with exit code $LASTEXITCODE"
        }
        $tarSizeMb = [math]::Round((Get-Item $tarPath).Length / 1MB, 2)
        Write-Host "==> Tarball size: $tarSizeMb MB"

        Write-Host "==> Ensuring app '$AppName' exists on '$Machine'..."
        $appsJson = caprover api -n $Machine -t /user/apps/appDefinitions -m GET -d "{}" -o true 2>&1 | Out-String
        if ($appsJson -notmatch "`"appName`":\s*`"$AppName`"") {
            Write-Host "Registering new stateless CapRover app '$AppName'..."
            caprover api -n $Machine -t /user/apps/appDefinitions/register -m POST -d "{`"appName`":`"$AppName`",`"hasPersistentData`":false}" -o true
            if ($LASTEXITCODE -ne 0) {
                throw "Failed to register app '$AppName' on '$Machine'"
            }
        }

        Write-Host "==> Deploying bundle to '$AppName' on '$Machine'..."
        caprover deploy -n $Machine -a $AppName --tarFile $tarFileName
        if ($LASTEXITCODE -ne 0) {
            throw "caprover deploy failed with exit code $LASTEXITCODE"
        }

        Write-Host "==> Ensuring base-domain HTTPS SSL is enabled..."
        $sslOut = caprover api -n $Machine -t /user/apps/appDefinitions/enablebasedomainssl -m POST -d "{`"appName`":`"$AppName`"}" -o true 2>&1 | Out-String
        Write-Host $sslOut.Trim()

        $rootDomainMatch = [regex]::Match($appsJson, '"rootDomain"\s*:\s*"([^"]+)"')
        if ($rootDomainMatch.Success) {
            $liveUrl = "https://$AppName.$($rootDomainMatch.Groups[1].Value)"
            Write-Host "==> Deployment complete! Live URL: $liveUrl"
        } else {
            Write-Host "==> Deployment complete for app '$AppName' on '$Machine'."
        }
    }
    finally {
        if (Test-Path $stageDir) {
            Remove-Item -Recurse -Force $stageDir -ErrorAction SilentlyContinue
        }
        if (Test-Path $tarPath) {
            Remove-Item -Force $tarPath -ErrorAction SilentlyContinue
        }
    }
}
finally {
    Pop-Location
}
