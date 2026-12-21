$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot\.."
function Check { if ($LASTEXITCODE -ne 0) { throw "failed: exit $LASTEXITCODE" } }

if (-not (Test-Path windows)) { flutter create --platforms=windows --org com.manzour --project-name manzour_app .; Check }
Copy-Item installer\manzour.ico windows\runner\resources\app_icon.ico -Force
flutter pub get; Check
flutter build windows --release; Check

# Visual C++ runtime beside the exe, so a clean PC can run it
$out = 'build\windows\x64\runner\Release'
foreach ($d in 'msvcp140.dll','vcruntime140.dll','vcruntime140_1.dll') { Copy-Item "$env:SystemRoot\System32\$d" $out -Force }

$version = ((Select-String -Path pubspec.yaml -Pattern '^version:\s*([\d\.]+)').Matches[0].Groups[1].Value)
$iscc = Get-ChildItem "${env:ProgramFiles(x86)}\Inno Setup*\ISCC.exe","$env:ProgramFiles\Inno Setup*\ISCC.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $iscc) { throw 'Install Inno Setup 6 first' }
& $iscc.FullName "/DAppVersion=$version" installer\manzour.iss; Check
