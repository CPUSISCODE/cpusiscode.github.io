<# : Farol Ponto - configurador do computador da loja (Cem Por Um Sistemas)
@echo off
title Farol Ponto - configurar o computador da loja
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ((Get-Content -LiteralPath '%~f0') -join [char]10)"
echo.
pause
exit /b
#>
# ============================================================================
#  Farol Ponto - configurador do computador da loja (webcam + impressora termica)
#  Cem Por Um Sistemas (CPUSIS)
#
#  O que ele faz, sem precisar ser administrador:
#   1. confere se o Google Chrome esta instalado;
#   2. acha a impressora termica (Epson TM-T20X ou outra de cupom) e deixa ela
#      como impressora PADRAO do Windows (e desliga o "Windows gerencia a padrao");
#   3. cria o atalho "Farol Ponto" na Area de Trabalho e na inicializacao do
#      Windows: Chrome em tela cheia no app do ponto, imprimindo direto na
#      impressora padrao, sem abrir a janela de impressao;
#   4. deixa a tela e o computador sem apagar/suspender quando estiver na tomada;
#   5. abre o Farol Ponto.
#  Nada e enviado para a internet por este arquivo. Pode rodar de novo sem problema.
# ============================================================================
$ErrorActionPreference = 'Continue'
$URL = 'https://cpusiscode.github.io/FAROL.CONTABIL/ponto/'
$PERFIL = Join-Path $env:LOCALAPPDATA 'FarolPonto'
$DRIVER = 'https://support.epson.net/setupnavi/?MKN=TM-T20X&PINF=swlist'

function Titulo($t) { Write-Host ''; Write-Host ('== ' + $t) -ForegroundColor Cyan }
function Ok($t) { Write-Host ('   [OK] ' + $t) -ForegroundColor Green }
function Aviso($t) { Write-Host ('   [!]  ' + $t) -ForegroundColor Yellow }

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  FAROL PONTO - configurar o computador da loja' -ForegroundColor Cyan
Write-Host '  Cem Por Um Sistemas' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

# ---------------------------------------------------------------- 1. Chrome
Titulo '1/5  Google Chrome'
$chrome = @(
  (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
  (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),
  (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe')
) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
if (-not $chrome) {
  Aviso 'O Google Chrome nao esta instalado. Vou abrir a pagina para baixar.'
  Aviso 'Instale o Chrome e rode este configurador de novo.'
  Start-Process 'https://www.google.com/chrome/'
  return
}
Ok ('Chrome encontrado: ' + $chrome)

# ---------------------------------------------------------------- 2. impressora termica
Titulo '2/5  Impressora termica'
$imps = @(Get-CimInstance -ClassName Win32_Printer -ErrorAction SilentlyContinue | Sort-Object Name)
$padrao = $imps | Where-Object { $_.Default } | Select-Object -First 1
$termica = $imps | Where-Object { $_.Name -match 'TM-?T20|TM-?T8|EPSON TM|Receipt|Termic|Thermal|POS-?(58|80)|80 ?mm|58 ?mm|Bematech|Elgin|Daruma|Tanca|Sweda|Control ?iD' } | Select-Object -First 1
if (-not $termica) {
  Aviso 'Nao achei uma impressora termica (de cupom) instalada neste computador.'
  if ($imps.Count -gt 0) {
    Write-Host '   Impressoras instaladas:'
    for ($i = 0; $i -lt $imps.Count; $i++) { Write-Host ('     ' + ($i + 1) + ') ' + $imps[$i].Name) }
    $r = Read-Host '   Digite o numero da impressora termica (ou so Enter se ela nao estiver na lista)'
    $n = 0
    if ([int]::TryParse($r, [ref]$n) -and $n -ge 1 -and $n -le $imps.Count) { $termica = $imps[$n - 1] }
  }
}
if (-not $termica) {
  Aviso 'Ligue a impressora no USB e instale o driver da Epson (EPSON Advanced Printer Driver).'
  Aviso 'Vou abrir a pagina oficial da Epson. Depois de instalar, rode este configurador de novo.'
  Start-Process $DRIVER
} else {
  try {
    # desliga o "Permitir que o Windows gerencie a impressora padrao", senao o Windows troca a padrao sozinho
    New-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows' -Name 'LegacyDefaultPrinterMode' -Value 1 -PropertyType DWord -Force | Out-Null
  } catch { }
  $feito = $false
  try { Invoke-CimMethod -InputObject $termica -MethodName SetDefaultPrinter -ErrorAction Stop | Out-Null; $feito = $true } catch { }
  if (-not $feito) { try { (New-Object -ComObject WScript.Network).SetDefaultPrinter($termica.Name); $feito = $true } catch { } }
  if ($feito) { Ok ('Impressora padrao: ' + $termica.Name) } else { Aviso ('Nao consegui deixar "' + $termica.Name + '" como padrao. Faca em Configuracoes > Impressoras.') }
  if ($padrao -and $padrao.Name -ne $termica.Name) { Aviso ('Antes a padrao era "' + $padrao.Name + '". Nas outras impressoras, escolha na hora de imprimir.') }
  if ($termica.WorkOffline) { Aviso 'A impressora aparece como OFFLINE: confira o cabo USB e se ela esta ligada.' }
}

# ---------------------------------------------------------------- 3. atalhos
Titulo '3/5  Atalho do Farol Ponto'
$argumentos = '--kiosk --kiosk-printing --autoplay-policy=no-user-gesture-required --no-first-run --no-default-browser-check --disable-session-crashed-bubble --disable-features=Translate --user-data-dir="' + $PERFIL + '" ' + $URL
$sh = New-Object -ComObject WScript.Shell
$lugares = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Startup'))
foreach ($pasta in $lugares) {
  try {
    $lnk = $sh.CreateShortcut((Join-Path $pasta 'Farol Ponto.lnk'))
    $lnk.TargetPath = $chrome
    $lnk.Arguments = $argumentos
    $lnk.WorkingDirectory = Split-Path -Parent $chrome
    $lnk.IconLocation = $chrome + ',0'
    $lnk.Description = 'Farol Ponto - ponto da loja (CPUSIS)'
    $lnk.Save()
    Ok ('Atalho criado em ' + $pasta)
  } catch { Aviso ('Nao consegui criar o atalho em ' + $pasta) }
}
Ok 'O Farol Ponto vai abrir sozinho toda vez que o computador ligar.'

# ---------------------------------------------------------------- 4. energia
Titulo '4/5  Tela sempre ligada'
foreach ($c in @('monitor-timeout-ac', 'standby-timeout-ac', 'hibernate-timeout-ac')) { & powercfg.exe /change $c 0 2>$null | Out-Null }
try { Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'ScreenSaveActive' -Value '0' } catch { }
Ok 'Na tomada, a tela nao apaga e o computador nao suspende. Protecao de tela desligada.'

# ---------------------------------------------------------------- 5. abrir
Titulo '5/5  Abrindo o Farol Ponto'
# fecha um Farol Ponto que ja esteja aberto (perfil proprio), para abrir de novo ja com as opcoes certas
Get-CimInstance -ClassName Win32_Process -Filter "Name = 'chrome.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -and $_.CommandLine.Contains($PERFIL) } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep -Seconds 1
Start-Process -FilePath $chrome -ArgumentList $argumentos
Ok 'Pronto. Na tela do ponto:'
Write-Host '     - toque em "Usar como ponto da loja" e digite o codigo de 8 numeros do RH;'
Write-Host '     - clique em "Permitir" quando o Chrome pedir a camera;'
Write-Host '     - toque em "testar a impressora" no rodape e confira o papel.'
Write-Host '   Para sair da tela cheia: Alt + F4. Para voltar: atalho "Farol Ponto" na Area de Trabalho.'
