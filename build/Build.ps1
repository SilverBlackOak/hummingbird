$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$project = Split-Path $PSScriptRoot -Parent
$payload = Join-Path ([IO.Path]::GetTempPath()) ("companions-" + [guid]::NewGuid() + ".zip")
$compiler = Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) "csc.exe"
$output = Join-Path $project "release\DesktopCompanions.exe"
try {
    [IO.Compression.ZipFile]::CreateFromDirectory((Join-Path $project "app"), $payload)
    & $compiler /nologo /target:winexe "/out:$output" "/resource:$payload,CompanionPayload" "/win32icon:$project\app\assets\DesktopCompanions_v12.ico" /reference:System.IO.Compression.dll /reference:System.IO.Compression.FileSystem.dll /reference:System.Windows.Forms.dll (Join-Path $PSScriptRoot "Launcher.cs")
    if ($LASTEXITCODE -ne 0) { throw "Launcher compiler exited with $LASTEXITCODE." }
} finally {
    if (Test-Path -LiteralPath $payload) { Remove-Item -LiteralPath $payload }
}

