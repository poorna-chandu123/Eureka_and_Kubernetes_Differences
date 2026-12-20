# Shared Windows PowerShell helper for local V2 Jenkins jobs only.
param([Parameter(Mandatory=$true)][ValidateSet('Check','Import','Deploy','Start','Stop')][string]$Mode)
$ErrorActionPreference = 'Stop'
$ns = 'banking-v2'
$node = 'desktop-control-plane'
$services = @('config-server','auth-server','customer-service','account-service','api-gateway','frontend')
$tags = @{'config-server'='v2-local';'auth-server'='v2-fix5';'customer-service'='v2-fix2';'account-service'='v2-fix1';'api-gateway'='v2-fix2';'frontend'='v2-local'}

# PowerShell 5 does not automatically stop on failed native commands.
function Run-Native {
    param([string]$Program,[string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program failed (exit $LASTEXITCODE): $Arguments" }
}
function K { Run-Native 'kubectl' (@('--context','docker-desktop') + $args) }
function Image-Name($service) { return "banking-${service}:$($tags[$service])" }
function Docker-Digest($image) {
    return (Run-Native 'docker' @('image','inspect',$image,'--format','{{.Id}}')).Trim()
}
function Node-Digest($image) {
    $lines = Run-Native 'docker' @('exec',$node,'ctr','-n','k8s.io','images','ls')
    $ref = "docker.io/library/$image"
    foreach ($line in $lines) {
        $fields = $line.Trim() -split '\s+'
        if ($fields[0] -eq $ref) { return $fields[2] }
    }
    throw "Image $ref not found in Kubernetes node"
}
function Wait-Ready($service) {
    K rollout status "deployment/$service-v2" -n $ns --timeout=600s
}
# Guard against accidentally deploying to AWS or another Kubernetes cluster.
$context = (Run-Native 'kubectl' @('config','current-context')).Trim()
if ($context -ne 'docker-desktop') { throw "Expected docker-desktop context, found $context" }
K get node $node --request-timeout=30s
if ($Mode -eq 'Check') { return }

if ($Mode -eq 'Import') {
    foreach ($service in $services) {
        $image = Image-Name $service
        $expected = Docker-Digest $image
        Write-Host "Importing $image ($expected)"
        # cmd.exe preserves binary image data; Windows PowerShell pipes may corrupt it.
        # Stream directly to containerd; no TAR file is created.
        Run-Native 'cmd.exe' @('/c',"docker save $image | docker exec -i $node ctr -n k8s.io images import -")
        # Verify the actual node tag, not just the pipeline exit code.
        if ((Node-Digest $image) -ne $expected) { throw "Image import digest mismatch for $image" }
    }
    return
}
if ($Mode -eq 'Deploy') {
    K apply -f (Join-Path $PSScriptRoot 'namespace-v2.yaml')
    foreach ($service in $services) { K apply -f (Join-Path $PSScriptRoot "$service-service-v2.yaml") }
    foreach ($service in $services) {
        $image = Image-Name $service
        $digest = Docker-Digest $image
        if ((Node-Digest $image) -ne $digest) { throw "Node image is not current: $image" }
        # The image tag stays fixed. Put its actual digest in the Pod template.
        # A changed digest triggers ONE rollout; an unchanged digest does not.
        # Apply the annotation and YAML together, avoiding apply + rollout restart.
        # If stopped, replicas: 1 starts the service. If missing, apply creates it.
        $source = Get-Content -Raw (Join-Path $PSScriptRoot "$service-deployment-v2.yaml")
        $pattern = '(?m)^  template:\r?\n    metadata:\r?\n'
        if ([regex]::Matches($source,$pattern).Count -ne 1) { throw "Unexpected template layout for $service" }
        $rendered = [regex]::Replace($source,$pattern,"  template:`n    metadata:`n      annotations:`n        banking.local/image-digest: `"$digest`"`n")
        $temp = [IO.Path]::GetTempFileName()
        try {
            [IO.File]::WriteAllText($temp,$rendered,(New-Object System.Text.UTF8Encoding($false)))
            K apply -f $temp
            Wait-Ready $service
            # CRI reports either config ID or a manifest/index digest depending on image format.
            $index = (Run-Native 'docker' @('exec',$node,'ctr','-n','k8s.io','content','get',$digest) | Out-String) | ConvertFrom-Json
            $manifestDigest = $digest
            $manifest = $index
            if ($index.manifests) {
                $platform = @($index.manifests | Where-Object { $_.platform.os -eq 'linux' -and $_.platform.architecture -eq 'amd64' })
                if ($platform.Count -ne 1) { throw "Expected one linux/amd64 image for $service" }
                $manifestDigest = $platform[0].digest
                $manifest = (Run-Native 'docker' @('exec',$node,'ctr','-n','k8s.io','content','get',$manifestDigest) | Out-String) | ConvertFrom-Json
            }
            if (-not $manifest.config.digest) { throw "Cannot determine image config digest for $service" }
            $allowed = @($digest,$manifestDigest,$manifest.config.digest)
            $pods = (K get pods -n $ns -l "app=$service-v2" -o json | Out-String) | ConvertFrom-Json
            $active = @($pods.items | Where-Object { -not $_.metadata.deletionTimestamp })
            if ($active.Count -ne 1) { throw "Expected one active Pod for $service" }
            $actual = ($active[0].status.containerStatuses[0].imageID -split '@')[-1]
            if ($actual -notin $allowed) { throw "Running image mismatch for $service : $actual" }
            Write-Host "Verified $service running image $actual"
        } finally { Remove-Item -LiteralPath $temp -Force }
    }
    return
}
if ($Mode -eq 'Start') {
    foreach ($service in $services) {
        K scale "deployment/$service-v2" --replicas=1 -n $ns
        Wait-Ready $service
    }
    return
}
if ($Mode -eq 'Stop') {
    K scale deployment --all --replicas=0 -n $ns
    # Scaling is asynchronous. Wait until the namespace has no Pods.
    $deadline = (Get-Date).AddSeconds(300)
    do {
        $pods = (K get pods -n $ns -o json --request-timeout=30s | Out-String) | ConvertFrom-Json
        if (@($pods.items).Count -eq 0) { return }
        Start-Sleep -Seconds 5
    } while ((Get-Date) -lt $deadline)
    throw 'Timed out waiting for V2 Pods to terminate.'
}
