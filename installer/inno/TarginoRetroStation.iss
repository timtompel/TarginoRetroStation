; Targino RetroStation - instalador profissional (Fase A)
; Inno Setup 6. O programa instalado e o mesmo de hoje (PowerShell);
; muda so a embalagem: assistente em portugues, atalhos e desinstalador.
; O instalador atual (Setup.cs) continua existindo como reserva.
;
; Compilar com installer\inno\Build-InnoSetup.ps1, que prepara a pasta
; de arquivos (stage) e chama o ISCC passando StageDir e MyAppVersion.

#ifndef MyAppVersion
  #define MyAppVersion "1.5.26"
#endif
#ifndef StageDir
  #error Compile pelo Build-InnoSetup.ps1 (StageDir nao definido)
#endif

#define MyAppName "Targino RetroStation"
#define MyAppPublisher "Emmanuel Targino"
#define MyAppURL "https://github.com/timtompel/TarginoRetroStation"
#define MyAppExeName "Abrir-TarginoRetroStation.cmd"

[Setup]
; AppId fixo: nao mudar entre versoes, senao o Windows trata como outro programa.
AppId={{D6409CF7-65DA-4F5B-93BD-C8087FAF5D89}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
; Instala dentro da pasta do Hydra ja existente (validado no [Code]).
; Por isso nao ha pasta padrao inventada: o usuario escolhe a pasta do Hydra.
DefaultDirName={userdocs}\Hydra
DisableDirPage=no
DirExistsWarning=no
UsePreviousAppDir=yes
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputBaseFilename=TarginoRetroStation-{#MyAppVersion}-SetupInno
SetupIconFile=..\..\assets\Launcher.ico
WizardImageFile=WizardImage.bmp
WizardSmallImageFile=WizardSmallImage.bmp
WizardStyle=modern
UninstallDisplayIcon={app}\TarginoRetroStation\Launcher.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ShowLanguageDialog=no
LicenseFile=TermoDeUso.txt

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
brazilianportuguese.SelectHydraDir=Escolha a pasta do Hydra ja instalado (a pasta que contem o hydra.exe). O Targino RetroStation e um complemento: o Hydra nao vem neste pacote. Se ainda nao tem o Hydra, baixe em hydrafrontend.com e instale primeiro.
english.SelectHydraDir=Choose the folder of your existing Hydra install (the folder containing hydra.exe). Targino RetroStation is a complement: Hydra is not included. If you do not have Hydra yet, download it from hydrafrontend.com and install it first.
brazilianportuguese.HydraNotFound=Nao encontramos o hydra.exe nesta pasta:%n%n%1%n%nEscolha a pasta raiz do Hydra ja instalado. Se ainda nao tem o Hydra, baixe em hydrafrontend.com, instale e volte aqui.
english.HydraNotFound=We could not find hydra.exe in this folder:%n%n%1%n%nChoose the root folder of your existing Hydra install. If you do not have Hydra yet, download it from hydrafrontend.com, install it and come back.
brazilianportuguese.CreateDesktopIcon=Criar atalho na Area de Trabalho
english.CreateDesktopIcon=Create a desktop shortcut
brazilianportuguese.LaunchNow=Abrir o Targino RetroStation agora
english.LaunchNow=Launch Targino RetroStation now

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
; Arquivos do programa. A pasta Dados fica fora desta entrada para nao
; sobrescrever configuracoes, favoritos e caches de quem ja usa.
Source: "{#StageDir}\TarginoRetroStation\*"; DestDir: "{app}\TarginoRetroStation"; Excludes: "Dados\*,Midia\*"; Flags: ignoreversion recursesubdirs createallsubdirs
; Modelos iniciais de Dados: so entram se ainda nao existirem e nunca
; sao apagados na desinstalacao. Midia (capas baixadas) nem e instalada,
; entao tambem fica preservada.
Source: "{#StageDir}\TarginoRetroStation\Dados\*"; DestDir: "{app}\TarginoRetroStation\Dados"; Flags: onlyifdoesntexist uninsneveruninstall recursesubdirs createallsubdirs
; Video de abertura: entra se nao existir, preservado na desinstalacao.
Source: "{#StageDir}\TarginoRetroStation\Midia\splash_tr.mp4"; DestDir: "{app}\TarginoRetroStation\Midia"; Flags: onlyifdoesntexist uninsneveruninstall skipifsourcedoesntexist
Source: "{#StageDir}\Abrir-TarginoRetroStation.cmd"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File ""{app}\TarginoRetroStation\Launcher.ps1"""; WorkingDir: "{app}"; IconFilename: "{app}\TarginoRetroStation\Launcher.ico"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File ""{app}\TarginoRetroStation\Launcher.ps1"""; WorkingDir: "{app}"; IconFilename: "{app}\TarginoRetroStation\Launcher.ico"; Tasks: desktopicon

[Run]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File ""{app}\TarginoRetroStation\Launcher.ps1"""; WorkingDir: "{app}"; Description: "{cm:LaunchNow}"; Flags: nowait postinstall skipifsilent

[Code]
procedure InitializeWizard;
begin
  WizardForm.SelectDirLabel.Caption := ExpandConstant('{cm:SelectHydraDir}');
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if CurPageID = wpSelectDir then
  begin
    if not FileExists(ExpandConstant('{app}\hydra.exe')) then
    begin
      MsgBox(FmtMessage(ExpandConstant('{cm:HydraNotFound}'), [ExpandConstant('{app}')]),
        mbError, MB_OK);
      Result := False;
    end;
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
  Tries: Integer;
  MarkerPath: String;
begin
  if CurStep = ssPostInstall then
  begin
    if WizardIsTaskSelected('preparehydra') and
       not (DirExists(ExpandConstant('{app}\roms')) and DirExists(ExpandConstant('{app}\cores'))) then
    begin
      if Exec(ExpandConstant('{app}\hydra.exe'), '', ExpandConstant('{app}'), SW_SHOWNORMAL, ewNoWait, ResultCode) then
      begin
        ForceDirectories(ExpandConstant('{app}\TarginoRetroStation\Dados'));
        MarkerPath := ExpandConstant('{app}\TarginoRetroStation\Dados\hydra-bootstrap.json');
        SaveStringToFile(MarkerPath,
          '{"Launched":"' + GetDateTimeString('yyyy-mm-dd', '-', '-') + '","HydraRoot":"' + ExpandConstant('{app}') + '"}',
          False);
        for Tries := 1 to 20 do
        begin
          if DirExists(ExpandConstant('{app}\roms')) and DirExists(ExpandConstant('{app}\cores')) then
            Break;
          Sleep(1000);
        end;
      end;
    end;
  end;
end;
