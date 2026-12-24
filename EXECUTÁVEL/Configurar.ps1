#requires -RunAsAdministrator
# =====================================================================
#  Configuracao pos-formatacao (somente Windows 11 Pro)
#  Edite somente o bloco $Config:  $true = aplica   $false = ignora
# =====================================================================
$Config = @{
    # Sistema
    RenomearPC               = $true    # pergunta o novo nome
    Dominio                  = ""       # ex.: "empresa.local"  (vazio = nao ingressa)
    DesativarInicioRapido    = $true
    HorarioAtivoUpdate       = $true    # sem reinicio de update entre 7h e 19h

    # Explorer (usuario atual e novos perfis)
    MostrarExtensoes         = $true
    AbrirEmEsteComputador    = $true

    # Politicas
    BloquearTelaMinutos      = 10       # 0 = desativado
    DesativarWidgets         = $true
    DesativarOneDrive        = $true
    BloquearContaMicrosoft   = $false
    BloquearPendrives        = $false   # bloqueia todo armazenamento removivel
    HabilitarRDP             = $false

    # Interface (arquivos na mesma pasta do script; "" = nao altera)
    PapelDeParede            = "fundo.jpg"
    TelaDeBloqueio           = "fundo.jpg"
    MenuIniciar              = "iniciar.json"
    TravarIniciar            = $true    # reaplica os fixados a cada logon
    IniciarAEsquerda         = $true
    PesquisaSoIcone          = $true
    OcultarVisaoDeTarefas    = $true
    SemSugestoesNoIniciar    = $true

    # Dos seus prints
    IconesAreaDeTrabalho     = $true    # Computador, Lixeira e Usuario
    NomeEsteComputador       = "Meu computador"    # "" = nao renomeia
    RedePrivada              = $true
    DescobertaECompartilhar  = $true
    OpcoesDoIniciar          = $true    # Recente desligado, Tudo em Lista
    OpcoesDoExplorador       = $true
    EnergiaEmTodosOsPlanos   = $true    # video, disco e suspensao: Nunca
    EnergiaNaBateriaTambem   = $true
    BotaoEnergiaDesliga      = $true
    OcultarBloquearNoMenu    = $true

    # Dos seus documentos
    AvisoRDPClassico         = $true    # Target: aviso antigo ao abrir .rdp
    DesativarControleApps    = $true    # Controle Inteligente de Aplicativos
    LogonConvidadoSMB        = $true    # mapeamento: passo 1
    SemAssinaturaSMB         = $true    # mapeamento: passo 2

    # Do melhorias.txt
    ProgramasPadrao          = $true    # Chrome, Adobe (.pdf) e WinRAR (.zip)
    BarraSoExploradorChrome  = $true
    AtalhoAdobe              = $true
    RemoverOneDrive          = $true
    PrivacidadeComoNosPrints = $true
    ProtecaoDoSistema        = $true    # ponto de restauracao no C:
    CriarUsuario             = "User"   # "" = nao cria
    SenhaUsuario             = ""       # vazio = o script pergunta
    UsuarioAdministrador     = $true

    # Programas via winget (apague ou acrescente linhas)
    Programas = @(
        "Google.Chrome"
        "9NKSQGP7F2NH"                  # WhatsApp (Microsoft Store)
        "RARLab.WinRAR"
        "RevoUninstaller.RevoUninstaller"
        "Adobe.Acrobat.Reader.64-bit"
    )
}
# =====================================================================

$ErrorActionPreference = "Stop"
$script:falhas = @()

$so = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion"
if ([int]$so.CurrentBuild -lt 22000 -or $so.EditionID -ne "Professional") {
    Write-Host "Este kit e somente para Windows 11 Pro. Nada foi alterado." -ForegroundColor Red
    exit 1
}
Start-Transcript -Path "$env:SystemDrive\pos-formatacao.log" -Append | Out-Null

function Passo($Nome, [scriptblock]$Acao) {
    try   { & $Acao; Write-Host "[OK]    $Nome" -ForegroundColor Green }
    catch { Write-Host "[FALHA] $Nome - $($_.Exception.Message)" -ForegroundColor Red
            $script:falhas += $Nome }
}

function Set-Reg($Caminho, $Nome, $Valor) {
    if (-not (Test-Path $Caminho)) { New-Item -Path $Caminho -Force | Out-Null }
    New-ItemProperty -Path $Caminho -Name $Nome -Value $Valor -PropertyType DWord -Force | Out-Null
}

function Testar-Saida($Comando) {
    if ($LASTEXITCODE -ne 0) { throw "$Comando retornou $LASTEXITCODE" }
}

# Grava no usuario atual e no perfil padrao (novos usuarios)
function Set-Usuario($Sub, $Nome, $Valor, $Tipo = "REG_DWORD") {
    $n = @("/ve"); if ($Nome) { $n = @("/v", $Nome) }    # "" = valor padrao
    reg add "HKCU\$Sub" @n /t $Tipo /d $Valor /f | Out-Null
    Testar-Saida "reg add"
    reg load "HKU\KitPadrao" "$env:SystemDrive\Users\Default\NTUSER.DAT" | Out-Null
    Testar-Saida "reg load"
    try     { reg add "HKU\KitPadrao\$Sub" @n /t $Tipo /d $Valor /f | Out-Null
              Testar-Saida "reg add" }
    finally { reg unload "HKU\KitPadrao" | Out-Null }
}

function Set-Explorer($Nome, $Valor) {
    Set-Usuario "Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" $Nome $Valor
}

function Set-Texto($Caminho, $Nome, $Valor) {
    if (-not (Test-Path $Caminho)) { New-Item -Path $Caminho -Force | Out-Null }
    New-ItemProperty -Path $Caminho -Name $Nome -Value $Valor -PropertyType String -Force | Out-Null
}

$pasta = "$env:ProgramData\PadraoEmpresa"
function Copiar-DoKit($Arquivo) {
    if (-not $Arquivo) { return $null }
    $origem = Join-Path $PSScriptRoot $Arquivo
    if (-not (Test-Path $origem)) {
        Write-Host "[PULADO] $Arquivo nao esta na pasta do kit" -ForegroundColor Yellow
        return $null
    }
    New-Item -ItemType Directory -Path $pasta -Force | Out-Null
    Copy-Item $origem $pasta -Force
    return (Join-Path $pasta $Arquivo)
}

# ---------- Perguntas (no inicio, o resto roda sozinho) ----------
$novoNome = ""
if ($Config.RenomearPC) {
    $novoNome = "$(Read-Host "Novo nome do PC (Enter mantem $env:COMPUTERNAME)")".Trim()
}
$senha = $null
if ($Config.CriarUsuario) {
    if ($Config.SenhaUsuario) { $senha = ConvertTo-SecureString $Config.SenhaUsuario -AsPlainText -Force }
    else { $senha = Read-Host "Senha para a conta $($Config.CriarUsuario)" -AsSecureString }
}
$cred = $null
if ($Config.Dominio) {
    $cred = Get-Credential -Message "Usuario com permissao para ingressar em $($Config.Dominio)"
}

# ---------- Sistema ----------
if ($Config.DesativarInicioRapido) {
    Passo "Desativar inicializacao rapida" {
        Set-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" HiberbootEnabled 0
    }
}
if ($Config.HorarioAtivoUpdate) {
    Passo "Horario ativo do Windows Update" {
        $k = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
        Set-Reg $k SetActiveHours 1
        Set-Reg $k ActiveHoursStart 7
        Set-Reg $k ActiveHoursEnd 19
    }
}

# ---------- Explorer ----------
if ($Config.MostrarExtensoes)      { Passo "Mostrar extensoes" { Set-Explorer HideFileExt 0 } }
if ($Config.AbrirEmEsteComputador) { Passo "Abrir em Este Computador" { Set-Explorer LaunchTo 1 } }

# ---------- Configuracoes dos prints ----------
if ($Config.IconesAreaDeTrabalho) {
    Passo "Icones da area de trabalho" {
        $ic = "Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel"
        Set-Usuario $ic "{20D04FE0-3AEA-1069-A2D8-08002B30309D}" 0    # Computador
        Set-Usuario $ic "{645FF040-5081-101B-9F08-00AA002F954E}" 0    # Lixeira
        Set-Usuario $ic "{59031a47-3f72-44a7-89c5-5595fe6b30ee}" 0    # Arquivos do usuario
        Set-Usuario $ic "{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}" 1    # Rede (oculto)
        Set-Usuario $ic "{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}" 1    # Painel (oculto)
    }
}
if ($Config.NomeEsteComputador) {
    Passo "Nome do icone do computador" {
        Set-Usuario "Software\Microsoft\Windows\CurrentVersion\Explorer\CLSID\{20D04FE0-3AEA-1069-A2D8-08002B30309D}" "" $Config.NomeEsteComputador REG_SZ
    }
}
if ($Config.RedePrivada) {
    Passo "Perfil de rede privado" {
        Get-NetConnectionProfile | Where-Object NetworkCategory -ne "DomainAuthenticated" |
            Set-NetConnectionProfile -NetworkCategory Private
    }
}
if ($Config.DescobertaECompartilhar) {
    Passo "Descoberta de rede e compartilhamento" {
        $perfis = "Private|Any"; if ($Config.Dominio) { $perfis = "Private|Domain|Any" }
        foreach ($g in "@FirewallAPI.dll,-32752", "@FirewallAPI.dll,-28502") {
            Get-NetFirewallRule -Group $g | Where-Object { "$($_.Profile)" -match $perfis } |
                Enable-NetFirewallRule
        }
        foreach ($sv in "fdPHost", "FDResPub", "SSDPSRV", "upnphost") {
            Set-Service $sv -StartupType Automatic; Start-Service $sv
        }
        Set-Reg "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\NcdAutoSetup\Private" AutoSetup 1
    }
}

$modos = @("/setacvalueindex")
if ($Config.EnergiaNaBateriaTambem) { $modos += "/setdcvalueindex" }
$planos = powercfg /list |
    Select-String '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}' |
    ForEach-Object { $_.Matches[0].Value }
if ($Config.EnergiaEmTodosOsPlanos) {
    Passo "Energia em todos os planos" {
        foreach ($pl in $planos) { foreach ($m in $modos) {
            powercfg $m $pl SUB_VIDEO VIDEOIDLE 0;      Testar-Saida "powercfg video"
            powercfg $m $pl SUB_DISK  DISKIDLE 0;       Testar-Saida "powercfg disco"
            powercfg $m $pl SUB_SLEEP STANDBYIDLE 0;    Testar-Saida "powercfg suspensao"
            powercfg $m $pl SUB_SLEEP HIBERNATEIDLE 0
        } }
        powercfg /setactive SCHEME_CURRENT
    }
}
if ($Config.BotaoEnergiaDesliga) {
    Passo "Botao de energia desliga" {
        foreach ($pl in $planos) { foreach ($m in $modos) {
            powercfg $m $pl SUB_BUTTONS PBUTTONACTION 3; Testar-Saida "powercfg botao"
        } }
        powercfg /setactive SCHEME_CURRENT
    }
}
if ($Config.OcultarBloquearNoMenu) {
    Passo "Ocultar Bloquear no menu da conta" {
        Set-Reg "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FlyoutMenuSettings" ShowLockOption 0
    }
}
if ($Config.OpcoesDoIniciar) {
    Passo "Opcoes do Iniciar" {
        $st = "Software\Microsoft\Windows\CurrentVersion\Start"
        Set-Usuario $st ShowRecentSection 0
        Set-Usuario $st ShowRecentList 0
        Set-Usuario $st AllAppsViewMode 2    # 2 = lista
        Set-Explorer Start_TrackDocs 1
        Set-Explorer Start_AccountNotifications 1
    }
}
if ($Config.OpcoesDoExplorador) {
    Passo "Opcoes do Explorador" {
        $ex = "Software\Microsoft\Windows\CurrentVersion\Explorer"
        Set-Usuario $ex ShowRecent 0
        Set-Usuario $ex ShowFrequent 1
        Set-Usuario $ex ShowRecommendations 0
        Set-Usuario $ex ShowCloudFilesInQuickAccess 1
    }
}
Passo "Atalho Dispositivos e Impressoras" {
    $lnk = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Dispositivos e Impressoras.lnk"
    $at = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
    $at.TargetPath   = "$env:windir\explorer.exe"
    $at.Arguments    = "shell:::{A8A91A66-3A7D-4424-8D24-04E180695C7A}"
    $at.IconLocation = "$env:windir\System32\DeviceCenter.dll,0"
    $at.Save()
}

# ---------- Interface ----------
$fundo = Copiar-DoKit $Config.PapelDeParede
if ($fundo) {
    Passo "Papel de parede" {
        $pol = "Software\Microsoft\Windows\CurrentVersion\Policies\System"
        Set-Usuario $pol Wallpaper $fundo REG_SZ
        Set-Usuario $pol WallpaperStyle 3 REG_SZ    # 3 = ajustar, 4 = preencher
    }
}
$bloqueio = Copiar-DoKit $Config.TelaDeBloqueio
if ($bloqueio) {
    # Nao e oficialmente suportado no Pro: conferir depois de reiniciar
    Passo "Tela de bloqueio" {
        $k = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP"
        Set-Reg   $k LockScreenImageStatus 1
        Set-Texto $k LockScreenImagePath $bloqueio
        Set-Texto $k LockScreenImageUrl  $bloqueio
    }
}
$layout = Copiar-DoKit $Config.MenuIniciar
if ($layout) {
    if ([int]$so.CurrentBuild -lt 26100) {
        Write-Host "[PULADO] Menu Iniciar exige Windows 11 24H2 ou mais novo" -ForegroundColor Yellow
    } else {
        Passo "Menu Iniciar" {
            $j = Get-Content $layout -Raw -Encoding UTF8 | ConvertFrom-Json
            $j | Add-Member -NotePropertyName applyOnce -NotePropertyValue (-not $Config.TravarIniciar) -Force
            [IO.File]::WriteAllText($layout, ($j | ConvertTo-Json -Depth 10))
            $k = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer"
            Set-Reg   $k ConfigureStartPins 1
            Set-Texto $k ConfigureStartPinsJSON $layout
        }
    }
}
if ($Config.IniciarAEsquerda)      { Passo "Iniciar a esquerda" { Set-Explorer TaskbarAl 0 } }
if ($Config.OcultarVisaoDeTarefas) { Passo "Ocultar visao de tarefas" { Set-Explorer ShowTaskViewButton 0 } }
if ($Config.SemSugestoesNoIniciar) { Passo "Sem sugestoes no Iniciar" { Set-Explorer Start_IrisRecommendations 0 } }
if ($Config.PesquisaSoIcone) {
    Passo "Pesquisa como icone" {
        Set-Usuario "Software\Microsoft\Windows\CurrentVersion\Search" SearchboxTaskbarMode 1
    }
}

# ---------- Politicas ----------
$sys = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System"

if ($Config.BloquearTelaMinutos -gt 0) {
    Passo "Bloqueio de tela" { Set-Reg $sys InactivityTimeoutSecs ($Config.BloquearTelaMinutos * 60) }
}
if ($Config.DesativarWidgets) {
    Passo "Desativar widgets/noticias" {
        Set-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Dsh" AllowNewsAndInterests 0
    }
}
if ($Config.DesativarOneDrive) {
    Passo "Desativar OneDrive" {
        Set-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive" DisableFileSyncNGSC 1
    }
}
if ($Config.BloquearContaMicrosoft) {
    Passo "Bloquear conta Microsoft" { Set-Reg $sys NoConnectedUser 3 }
}
if ($Config.HabilitarRDP) {
    Passo "Habilitar RDP" {
        Set-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server" fDenyTSConnections 0
        Enable-NetFirewallRule -Group "@FirewallAPI.dll,-28752"
    }
}
if ($Config.BloquearPendrives) {
    Passo "Bloquear armazenamento removivel" {
        Set-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\RemovableStorageDevices" Deny_All 1
    }
}

# ---------- Configuracoes dos documentos ----------
if ($Config.AvisoRDPClassico) {
    # Reverte a protecao de abril/2026; a Microsoft pode remover este valor
    Passo "Aviso antigo do RDP (Target)" {
        Set-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services\Client" RedirectionWarningDialogVersion 1
    }
}
if ($Config.DesativarControleApps) {
    Passo "Desativar Controle Inteligente de Aplicativos" {
        Set-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy" VerifiedAndReputablePolicyState 0
        CiTool.exe -r -json | Out-Null
        Testar-Saida "CiTool"
    }
}
if ($Config.LogonConvidadoSMB) {
    Passo "Habilitar logon de convidado (SMB)" {
        Set-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\LanmanWorkstation" AllowInsecureGuestAuth 1
    }
}
if ($Config.SemAssinaturaSMB) {
    Passo "Nao exigir assinatura SMB" {
        Set-SmbClientConfiguration -RequireSecuritySignature $false -Force
    }
}
# RequireSecureNegotiate ficou de fora: o Windows 10/11 nao permite mais desativar.

# ---------- Programas ----------
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "Preparando o winget (pode levar alguns minutos)..."
    try { Add-AppxPackage -RegisterByFamilyName -MainPackage Microsoft.DesktopAppInstaller_8wekyb3d8bbwe } catch {}
    for ($i = 0; $i -lt 30 -and -not (Get-Command winget -ErrorAction SilentlyContinue); $i++) { Start-Sleep 10 }
}
if ($Config.Programas.Count -gt 0) {
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        foreach ($id in $Config.Programas) {
            Passo "Instalar $id" {
                winget install --id $id -e --silent --accept-package-agreements --accept-source-agreements
                Testar-Saida "winget"
            }
        }
    } else {
        Write-Host "winget indisponivel: atualize o 'Instalador de Aplicativo' na Microsoft Store e rode de novo." -ForegroundColor Yellow
        $script:falhas += "Programas"
    }
}

# ---------- Depois dos programas ----------
if ($Config.ProgramasPadrao) {
    $apps = Copiar-DoKit "apps.xml"
    if ($apps) {
        Passo "Programas padrao (usuarios novos)" {
            dism /online "/Import-DefaultAppAssociations:$apps" | Out-Null
            Testar-Saida "dism"
            if ($Config.Dominio) {
                Set-Texto "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" DefaultAssociationsConfiguration $apps
            }
        }
    }
}
if ($Config.BarraSoExploradorChrome) {
    $barra = Copiar-DoKit "barra.xml"
    if ($barra) {
        Passo "Barra de tarefas: Explorador e Chrome" {
            $k = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer"
            Set-Texto $k StartLayoutFile $barra
            Set-Reg   $k LockedStartLayout 1
            Set-Explorer ShowCopilotButton 0
        }
    }
}
if ($Config.AtalhoAdobe) {
    Passo "Atalho do Adobe na area de trabalho" {
        $desk = "$env:PUBLIC\Desktop"
        if (-not (Get-ChildItem $desk -Filter "*Acrobat*.lnk")) {
            $exe = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\Acrobat.exe").'(default)'
            $at = (New-Object -ComObject WScript.Shell).CreateShortcut("$desk\Adobe Acrobat.lnk")
            $at.TargetPath = $exe.Trim('"')
            $at.Save()
        }
    }
}
if ($Config.RemoverOneDrive) {
    Passo "Remover OneDrive" {
        Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force
        $od = "$env:SystemRoot\System32\OneDriveSetup.exe"
        if (Test-Path $od) { Start-Process $od "/uninstall" -Wait }
        reg load "HKU\KitPadrao" "$env:SystemDrive\Users\Default\NTUSER.DAT" | Out-Null
        Testar-Saida "reg load"
        cmd /c 'reg delete "HKU\KitPadrao\Software\Microsoft\Windows\CurrentVersion\Run" /v OneDriveSetup /f >nul 2>&1'
        reg unload "HKU\KitPadrao" | Out-Null
    }
}
if ($Config.PrivacidadeComoNosPrints) {
    Passo "Privacidade" {
        $pm = "HKLM:\SOFTWARE\Policies\Microsoft"
        Set-Reg "$pm\FindMyDevice" AllowFindMyDevice 0
        Set-Reg "$pm\Windows\DataCollection" AllowTelemetry 1
        Set-Reg "$pm\Windows\TextInput" AllowLinguisticDataCollection 0
        Set-Reg "$pm\Windows\LocationAndSensors" DisableLocation 1
        Set-Usuario "Software\Microsoft\Windows\CurrentVersion\Privacy" TailoredExperiencesWithDiagnosticDataEnabled 0
    }
}
$criado = $false
if ($Config.CriarUsuario) {
    if ($env:USERNAME -eq $Config.CriarUsuario) {
        Write-Host "[AVISO] Voce ja esta em '$env:USERNAME': os programas padrao so valem para conta nova." -ForegroundColor Yellow
    } else {
        Passo "Criar conta $($Config.CriarUsuario)" {
            if (-not (Get-LocalUser -Name $Config.CriarUsuario -ErrorAction SilentlyContinue)) {
                New-LocalUser -Name $Config.CriarUsuario -Password $senha -PasswordNeverExpires | Out-Null
                Add-LocalGroupMember -SID "S-1-5-32-545" -Member $Config.CriarUsuario
                if ($Config.UsuarioAdministrador) {
                    Add-LocalGroupMember -SID "S-1-5-32-544" -Member $Config.CriarUsuario
                }
            }
            $script:criado = $true
        }
        # WhatsApp da Store e por usuario: instala no primeiro logon da conta nova
        Passo "WhatsApp no primeiro logon" {
            Set-Usuario "Software\Microsoft\Windows\CurrentVersion\RunOnce" InstalarWhatsApp "cmd /c timeout /t 90 & winget install --id 9NKSQGP7F2NH -e --silent --accept-package-agreements --accept-source-agreements" REG_SZ
        }
    }
}

# ---------- Nome e dominio (por ultimo) ----------
$mudarNome = $novoNome -and ($novoNome -ne $env:COMPUTERNAME)
if ($Config.Dominio) {
    Passo "Ingressar em $($Config.Dominio)" {
        $p = @{ DomainName = $Config.Dominio; Credential = $cred; Force = $true }
        if ($mudarNome) { $p.NewName = $novoNome }
        Add-Computer @p
    }
} elseif ($mudarNome) {
    Passo "Renomear para $novoNome" { Rename-Computer -NewName $novoNome -Force }
}

# ---------- Protecao do sistema ----------
if ($Config.ProtecaoDoSistema) {
    Passo "Protecao do sistema e ponto de restauracao" {
        Enable-ComputerRestore -Drive "$env:SystemDrive\"
        vssadmin Resize ShadowStorage "/For=$env:SystemDrive" "/On=$env:SystemDrive" /MaxSize=5% | Out-Null
        Set-Reg "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" SystemRestorePointCreationFrequency 0
        Checkpoint-Computer -Description "Pos-formatacao" -RestorePointType MODIFY_SETTINGS
    }
}

# Apaga a conta temporaria quando a conta nova entrar pela primeira vez
if ($env:USERNAME -eq "Instalador" -and $criado -and $Config.UsuarioAdministrador) {
    Passo "Agendar remocao da conta Instalador" {
        $cmd = "Remove-LocalUser Instalador; Get-CimInstance Win32_UserProfile | Where-Object LocalPath -like '*\Instalador' | Remove-CimInstance; Unregister-ScheduledTask RemoverInstalador -Confirm:`$false"
        $acao = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -WindowStyle Hidden -Command `"$cmd`""
        $gat  = New-ScheduledTaskTrigger -AtLogOn -User $Config.CriarUsuario
        Register-ScheduledTask RemoverInstalador -Action $acao -Trigger $gat -User "SYSTEM" -RunLevel Highest -Force | Out-Null
    }
}

# ---------- Resumo ----------
Write-Host ""
if ($script:falhas.Count -eq 0) { Write-Host "Concluido sem falhas." -ForegroundColor Green }
else { Write-Host "Falharam: $($script:falhas -join ', ')" -ForegroundColor Yellow }
Write-Host "Log em $env:SystemDrive\pos-formatacao.log"
$r = Read-Host "Reiniciar agora? (S/N)"
Stop-Transcript | Out-Null
if ($r -match '^[sS]') { Restart-Computer -Force }
