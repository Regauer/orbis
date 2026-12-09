# ============================================================
#  DIAGNOSTICO DA GPU - somente leitura. NAO altera nada.
#  Investiga a placa NVIDIA (GTX 1650) e gera relatorio-gpu.txt
# ============================================================

. (Join-Path $PSScriptRoot 'comum.ps1')
$Relatorio = Join-Path $PastaRel "relatorio-gpu.txt"
$script:L = New-Object System.Collections.Generic.List[string]

function Add-L([string]$t, [string]$cor = "Gray") { $script:L.Add($t); Write-Host $t -ForegroundColor $cor }
function Sec([string]$t) { Add-L ""; Add-L ("=" * 70) "Cyan"; Add-L ("== " + $t) "Cyan"; Add-L ("=" * 70) "Cyan" }
function Prop([string]$id, [string]$chave) {
    try { return (Get-PnpDeviceProperty -InstanceId $id -KeyName $chave -ErrorAction Stop).Data } catch { return $null }
}

Add-L ("DIAGNOSTICO DA GPU - " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss"))
Add-L "Somente leitura. Nada e alterado no computador."

# ---------- 1) placas de video ----------
Sec "1. PLACAS DE VIDEO (atuais e ja vistas pelo Windows)"
$todas = @(Get-PnpDevice -Class Display -ErrorAction SilentlyContinue)
foreach ($d in $todas) {
    Add-L ("{0,-40} presente={1,-5} status={2} problema={3}" -f $d.FriendlyName, $d.Present, $d.Status, $d.Problem)
    Add-L ("   ID: " + $d.InstanceId) "DarkGray"
}

$nv = @(Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match '^PCI\\VEN_10DE' -and $_.Class -eq 'Display' })
$nvPresente = @($nv | Where-Object { $_.Present })
$nvId = $null
if ($nv.Count -gt 0) { $nvId = $nv[0].InstanceId }

# ---------- 2) historico e porta PCIe ----------
Sec "2. HISTORICO DA NVIDIA E DA PORTA PCIe ONDE ELA FICA"
$portaPresente = $null
if ($nvId) {
    Add-L ("Modelo (ID)           : " + $nvId.Substring(0, [math]::Min(40, $nvId.Length)))
    if ($nvId -match 'DEV_1F9D') { Add-L "Identificado como      : GeForce GTX 1650 Mobile / Max-Q" }
    Add-L ("Primeira instalacao   : " + (Prop $nvId 'DEVPKEY_Device_FirstInstallDate'))
    Add-L ("Ultima vez detectada  : " + (Prop $nvId 'DEVPKEY_Device_LastArrivalDate'))
    Add-L ("Driver que ela usava  : " + (Prop $nvId 'DEVPKEY_Device_DriverProvider') + " " + (Prop $nvId 'DEVPKEY_Device_DriverVersion'))
    $pai = Prop $nvId 'DEVPKEY_Device_Parent'
    if ($pai) {
        $p = Get-PnpDevice -InstanceId $pai -ErrorAction SilentlyContinue
        if ($p) {
            $portaPresente = [bool]$p.Present
            Add-L ("Porta PCIe da GPU     : " + $p.FriendlyName + " | presente agora: " + $p.Present)
            Add-L ("Porta vista pela ultima vez: " + (Prop $pai 'DEVPKEY_Device_LastArrivalDate'))
        }
    }
} else {
    Add-L "O Windows nao tem registro de nenhuma placa NVIDIA neste computador."
}
Add-L ("Boot atual            : " + (Get-CimInstance Win32_OperatingSystem).LastBootUpTime)

# ---------- 3) drivers ----------
Sec "3. DRIVERS NVIDIA INSTALADOS"
$drv = @(Get-WindowsDriver -Online -ErrorAction SilentlyContinue | Where-Object { $_.ProviderName -match 'NVIDIA' })
foreach ($x in $drv) { Add-L ("{0}  v{1}" -f [IO.Path]::GetFileName($x.OriginalFileName), $x.Version) }
$temDriverVideo = @($drv | Where-Object { $_.OriginalFileName -match 'nv_dispi|nvlt|nvami|nvdm|nvhm' }).Count -gt 0
if (-not $temDriverVideo) { Add-L "Driver de VIDEO da NVIDIA (nvlddmkm): NAO instalado (so audio/plataforma)." "Yellow" }

# ---------- 4) telas azuis ligadas a video ----------
Sec "4. TELAS AZUIS (BSOD) E DESLIGAMENTOS INESPERADOS"
$codVideo = @{ '0x00000113' = 'VIDEO_DXGKRNL_FATAL_ERROR (falha grave no sistema de video)'
               '0x00000116' = 'VIDEO_TDR_FAILURE (placa parou de responder)'
               '0x00000117' = 'VIDEO_TDR_TIMEOUT'
               '0x0000010e' = 'VIDEO_MEMORY_MANAGEMENT_INTERNAL'
               '0x00000119' = 'VIDEO_SCHEDULER_INTERNAL_ERROR'
               '0x0000009f' = 'DRIVER_POWER_STATE_FAILURE (dispositivo nao acordou)' }
$bsodVideo = 0; $bsodNv = 0
$ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001 } -MaxEvents 30 -ErrorAction SilentlyContinue)
foreach ($e in $ev) {
    $m = [regex]::Match($e.Message, '0x[0-9a-fA-F]{8}')
    $cod = if ($m.Success) { $m.Value.ToLower() } else { '?' }
    $desc = $codVideo[$cod]
    $ehNv = ($e.Message -match '10de' -and $e.Message -match '1f9d')
    if ($desc) { $bsodVideo++ }
    if ($ehNv) { $bsodNv++ }
    $extra = ""
    if ($desc) { $extra = " -> " + $desc }
    if ($ehNv) { $extra += "  [cita a NVIDIA 10DE:1F9D]" }
    Add-L ("{0}  {1}{2}" -f $e.TimeCreated, $cod, $extra) $(if ($desc) { "Yellow" } else { "Gray" })
}
if ($ev.Count -eq 0) { Add-L "Nenhuma tela azul registrada." "Green" }
$kp = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41 } -MaxEvents 50 -ErrorAction SilentlyContinue)
Add-L ("Desligamentos inesperados (Kernel-Power 41): " + $kp.Count + $(if ($kp.Count -gt 0) { " | ultimo em " + $kp[0].TimeCreated } else { "" }))
$whea = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger' } -MaxEvents 20 -ErrorAction SilentlyContinue)
Add-L ("Erros de hardware WHEA: " + $whea.Count)

# ---------- 5) firmware ----------
Sec "5. BIOS / MODELO"
try {
    $cs = Get-CimInstance Win32_ComputerSystem; $bi = Get-CimInstance Win32_BIOS
    Add-L ("Modelo: " + $cs.Manufacturer + " " + $cs.Model)
    Add-L ("BIOS  : " + $bi.SMBIOSBIOSVersion + " de " + $bi.ReleaseDate)
} catch { }

# ---------- 6) veredito ----------
Sec "6. CONCLUSAO"
if ($nvPresente.Count -gt 0) {
    $d = $nvPresente[0]
    if ($d.Status -eq 'OK' -and $temDriverVideo) {
        Add-L "A NVIDIA esta presente e funcionando. Se o jogo nao usa ela, configure em" "Green"
        Add-L "Configuracoes > Sistema > Tela > Elementos graficos > Alto desempenho."
    } elseif ([string]$d.Problem -match 'DISABLED') {
        Add-L "A GTX 1650 esta DESLIGADA de proposito (defeito de hardware ja confirmado)." "Yellow"
        Add-L "  Ela causava telas azuis; desligada, o notebook fica estavel usando a Intel UHD."
        Add-L "  NAO reinstale o driver da NVIDIA: isso religa a placa e volta a travar."
        Add-L "  Leve o RELATORIO-GPU-PARA-TECNICO.txt (Area de Trabalho) a uma assistencia."
    } else {
        Add-L ("A NVIDIA aparece, mas com problema (" + $d.Problem + "). Isso costuma ser DRIVER:") "Yellow"
        Add-L "  1) Baixe o driver no site oficial da NVIDIA (GeForce GTX 1650, Notebook) ou no site da Acer."
        Add-L "  2) Instale com 'Instalacao limpa' e reinicie."
    }
} elseif ($nvId) {
    Add-L "A GTX 1650 NAO aparece mais no barramento PCIe." "Red"
    if ($portaPresente -eq $false) {
        Add-L "E nao foi so a placa: a PORTA PCIe x16 da CPU onde ela fica (PEG10) tambem sumiu." "Red"
        Add-L "Isso acontece quando, ao ligar, o BIOS nao encontra nada respondendo naquela porta"
        Add-L "e a desliga. Nao e problema de driver nem de Windows: o Windows nem chega a ver a placa."
    }
    if ($bsodNv -gt 0 -or $bsodVideo -gt 0) {
        Add-L ("Antes de sumir ela causou " + $bsodVideo + " tela(s) azul(is) de video (" + $bsodNv + " citando a GTX 1650 pelo ID).")
        Add-L "Esse padrao (travamentos de video -> placa some de vez) e tipico de falha de HARDWARE:"
        Add-L "chip da GPU, memoria de video (VRAM) ou a alimentacao dela na placa-mae."
    }
    Add-L ""
    Add-L "O QUE AINDA DA PRA TENTAR EM CASA (seguro, nao custa nada):" "Yellow"
    Add-L "  1) Reset de energia: desligue, tire o carregador, segure o botao POWER por 60 segundos."
    Add-L "     Se embaixo do notebook houver um furinho 'battery reset', aperte com um clipe por 10s."
    Add-L "     Espere 1 minuto, ligue o carregador e ligue o PC."
    Add-L "  2) BIOS: ligue apertando F2 > aba Exit > 'Load Setup Defaults' > 'Exit Saving Changes'."
    Add-L "  3) Rode este diagnostico de novo. Se a 'Porta PCIe' voltar a aparecer, era travamento de firmware."
    Add-L ""
    Add-L "SE CONTINUAR SUMIDA: e caso de assistencia tecnica (placa-mae). Diga ao tecnico:" "Yellow"
    Add-L "  'GTX 1650 nao enumera no PCIe; a root port PEG10 (8086:9A01) tambem sumiu;"
    Add-L "   antes teve BSOD 0x113 / 0x116 / 0x10E citando 10DE:1F9D.'"
    Add-L "  Na garantia da Acer isso e coberto. Fora dela, peca orcamento de reparo da placa-mae."
    Add-L "  NAO compre driver, programa ou 'otimizador' prometendo ressuscitar a placa."
} else {
    Add-L "Nao ha sinal de placa NVIDIA neste computador. Confira o modelo exato na etiqueta embaixo do notebook."
}
Add-L ""
Add-L "Enquanto isso o PC roda na Intel UHD Graphics (integrada). O otimizador do kit ja e ajustado pra isso."

$script:L | Set-Content -Path $Relatorio -Encoding UTF8
Write-Host ""
Write-Host ("Relatório salvo em: " + $Relatorio) -ForegroundColor Green
