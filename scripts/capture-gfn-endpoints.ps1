# GeForce NOW açıkken ağ uç noktalarını yakalar.
# Kullanım: GFN'i açın, Network Test veya bir oyun başlatın, sonra:
#   .\capture-gfn-endpoints.ps1 -Seconds 120
# Çıktı: $env:TEMP\gfn-capture.txt

param(
    [int]$Seconds = 120,
    [string]$OutFile = "$env:TEMP\gfn-capture.txt"
)

"start $(Get-Date -Format HH:mm:ss)" | Out-File $OutFile -Encoding utf8

1..$Seconds | ForEach-Object {
    $pids = @(Get-Process GeForceNOW, GeForceNOWContainer -ErrorAction SilentlyContinue).Id

    $tcp = Get-NetTCPConnection -OwningProcess $pids -ErrorAction SilentlyContinue |
        Where-Object {
            $_.State -eq 'Established' -and
            $_.RemoteAddress -notmatch '^(127\.|192\.168\.|10\.|172\.(1[6-9]|2\d|3[01])\.)'
        } |
        ForEach-Object { "TCP $($_.RemoteAddress):$($_.RemotePort)" }

    $udp = Get-NetUDPEndpoint -OwningProcess $pids -ErrorAction SilentlyContinue |
        ForEach-Object { "UDP:$($_.LocalPort)" }

    $line = "$(Get-Date -Format HH:mm:ss) | " + (($tcp + $udp | Sort-Object -Unique) -join ', ')
    if ($line -notmatch '\| $') {
        $line | Out-File $OutFile -Encoding utf8 -Append
    }

    Start-Sleep -Seconds 1
}

"done $(Get-Date -Format HH:mm:ss)" | Out-File $OutFile -Encoding utf8 -Append
Write-Host "Bitti: $OutFile"
