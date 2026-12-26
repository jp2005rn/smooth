# Compara dois smooth.exe parados, um de cada vez, com a mesma configuração.
# Só lê contadores do Windows. As cópias abrem com --try e uma pasta de dados temporária própria:
# o Smooth instalado, a pasta dele e a barra do Windows não são tocados.
#
#   powershell -ExecutionPolicy Bypass -File medir.ps1 -A oficial.exe -B meu.exe
#
# -Config  um config.toml para usar nas duas (é copiado, o original não muda)
# -Minutos quanto tempo medir cada uma (padrão 5)
# -Espera  segundos para assentar antes de medir (padrão 60)
# -Voltas  repetições alternadas A, B, A, B (padrão 1)
# -C       um terceiro executável, opcional: A, B, C, A, B, C
# -Fotos   pasta para uma foto da tela de cada um, tirada depois de medir (opcional)
# DwmMs é o processador gasto no mesmo tempo pelo compositor do Windows, que desenha o vidro.
param(
    [Parameter(Mandatory)] [string]$A,
    [Parameter(Mandatory)] [string]$B,
    [string]$C,
    [string]$Fotos,
    [string]$Config,
    [double]$Minutos = 5,
    [int]$Espera = 60,
    [int]$Voltas = 1
)
$ErrorActionPreference = 'Stop'
$A = (Resolve-Path -LiteralPath $A).Path
$B = (Resolve-Path -LiteralPath $B).Path
if ($C) { $C = (Resolve-Path -LiteralPath $C).Path }
if ($Config) { $Config = (Resolve-Path -LiteralPath $Config).Path }
$antes = $env:SMOOTH_HOME

function Dwm { $n = 0; Get-CimInstance Win32_Process -Filter "Name='dwm.exe'" | ForEach-Object { $n += ($_.KernelModeTime + $_.UserModeTime) / 1e4 }; $n }
function Foto([string]$nome) {
    $arquivo = Join-Path $Fotos "$nome.png"
    if (Test-Path -LiteralPath $arquivo) { return }
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $t = [Windows.Forms.SystemInformation]::VirtualScreen
    $i = New-Object Drawing.Bitmap $t.Width, $t.Height
    $g = [Drawing.Graphics]::FromImage($i); $g.CopyFromScreen($t.X, $t.Y, 0, 0, $i.Size)
    $i.Save($arquivo); $g.Dispose(); $i.Dispose()
}

function Medir([string]$nome, [string]$exe) {
    $pasta = Join-Path ([IO.Path]::GetTempPath()) ("smooth-medicao-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $pasta | Out-Null
    $texto = if ($Config) { [IO.File]::ReadAllText($Config) } else { "[general]`nwelcomed = true`nupdates = false`n" }
    [IO.File]::WriteAllText((Join-Path $pasta 'config.toml'), $texto)
    $env:SMOOTH_HOME = $pasta
    $p = $null
    try {
        $p = Start-Process -FilePath $exe -ArgumentList '--try' -PassThru
        $null = $p.Handle
        Start-Sleep -Seconds $Espera
        $p.Refresh()
        if ($p.HasExited) { throw "$nome fechou sozinho (código $($p.ExitCode)). Veja se o antivírus o bloqueou; se foi isso, pare aqui." }
        $inicio = $p.PrivateMemorySize64
        $dwm = Dwm
        $cpu = $p.TotalProcessorTime.TotalMilliseconds
        $relogio = [Diagnostics.Stopwatch]::StartNew()
        Start-Sleep -Seconds ([int]($Minutos * 60))
        $p.Refresh()
        if ($p.HasExited) { throw "$nome fechou durante a medição (código $($p.ExitCode))." }
        $gasto = $p.TotalProcessorTime.TotalMilliseconds - $cpu
        $dwm = (Dwm) - $dwm
        $r = [pscustomobject]@{
            Nome         = $nome
            InicioMB     = [math]::Round($inicio / 1MB, 2)
            MemoriaMB    = [math]::Round($p.PrivateMemorySize64 / 1MB, 2)
            CpuMs        = [math]::Round($gasto, 1)
            CpuPct       = [math]::Round(100 * $gasto / $relogio.ElapsedMilliseconds, 4)
            DwmMs        = [math]::Round($dwm, 1)
            Threads      = $p.Threads.Count
            Handles      = $p.HandleCount
            ExecutavelKB = [math]::Round((Get-Item -LiteralPath $exe).Length / 1KB, 1)
        }
        if ($Fotos) { Foto $nome }
        $r
    } finally {
        if ($p -and -not $p.HasExited) {
            # Pede para sair pela pasta de dados desta cópia; só ela atende.
            Start-Process -FilePath $exe -ArgumentList '--quit' -Wait
            if (-not $p.WaitForExit(10000)) { $p.Kill(); $p.WaitForExit() }
        }
        $env:SMOOTH_HOME = $antes
        Start-Sleep -Seconds 2
        Remove-Item -LiteralPath $pasta -Recurse -Force -ErrorAction SilentlyContinue
    }
}

$tudo = foreach ($v in 1..$Voltas) {
    Write-Host "Volta $v de $Voltas. Não mexa no mouse sobre a barra de teste."
    Medir 'A' $A
    Medir 'B' $B
    if ($C) { Medir 'C' $C }
}
$tudo | Format-Table -AutoSize | Out-String -Width 200 | Write-Host

$media = { param($n, $c) ($tudo | Where-Object Nome -eq $n | Measure-Object $c -Average).Average }
foreach ($n in @('B'; if ($C) { 'C' })) {
    Write-Host "Diferença, $n menos A (média das voltas):"
    foreach ($k in 'MemoriaMB', 'CpuMs', 'CpuPct', 'DwmMs', 'Threads', 'Handles', 'ExecutavelKB') {
        '{0,-13} {1,10:+0.####;-0.####;0}' -f $k, ((& $media $n $k) - (& $media 'A' $k)) | Write-Host
    }
}
Write-Host 'Limites por peça: até 1 MB de memória, até 100 KB de executável, processador sem diferença mensurável.'
