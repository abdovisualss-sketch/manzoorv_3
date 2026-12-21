#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{7E1C4B2A-93D5-4F6E-A8B1-2C5D9E0F4A61}
AppName=منظور
AppVersion={#AppVersion}
AppPublisher=مجلة منظور
VersionInfoVersion={#AppVersion}
DefaultDirName={autopf}\Manzour
DefaultGroupName=منظور
DisableProgramGroupPage=yes
DisableWelcomePage=no
DisableDirPage=no
MinVersion=10.0
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
WizardStyle=modern
WizardImageFile=wizard.bmp
WizardSmallImageFile=small.bmp
SetupIconFile=manzour.ico
UninstallDisplayIcon={app}\manzour_app.exe
UninstallDisplayName=منظور
CloseApplications=yes
Compression=lzma2/max
SolidCompression=yes
OutputDir=output
OutputBaseFilename=Manzour-Setup-{#AppVersion}-x64

[Languages]
Name: "ar"; MessagesFile: "compiler:Languages\Arabic.isl"

[Messages]
ar.WelcomeLabel1=أهلًا بيك في منظور
ar.WelcomeLabel2=مجلة عن الإعاقة: الأعداد والأنشطة على الكمبيوتر.%n%nالإصدار {#AppVersion}

[Tasks]
Name: "desktop"; Description: "إضافة اختصار على سطح المكتب"
Name: "startmenu"; Description: "إضافة اختصار في قائمة ابدأ"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Excludes: "*.lib,*.exp"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\منظور"; Filename: "{app}\manzour_app.exe"; Tasks: startmenu
Name: "{autodesktop}\منظور"; Filename: "{app}\manzour_app.exe"; Tasks: desktop

[Run]
Filename: "{app}\manzour_app.exe"; Description: "تشغيل منظور"; Flags: nowait postinstall skipifsilent

[Code]
var FreeLabel: TNewStaticText;

procedure UpdateFree(Sender: TObject);
var Free, Total: Int64;
begin
  if GetSpaceOnDisk64(ExtractFileDrive(WizardDirValue) + '\', Free, Total) then
    FreeLabel.Caption := 'المساحة المتاحة: ' + IntToStr(Free div 1048576) + ' MB'
  else
    FreeLabel.Caption := '';
end;

procedure InitializeWizard;
begin
  FreeLabel := TNewStaticText.Create(WizardForm);
  FreeLabel.Parent := WizardForm.SelectDirPage;
  FreeLabel.Top := WizardForm.DiskSpaceLabel.Top - ScaleY(22);
  FreeLabel.Left := WizardForm.DiskSpaceLabel.Left;
  WizardForm.DirEdit.OnChange := @UpdateFree;
  UpdateFree(nil);
end;
