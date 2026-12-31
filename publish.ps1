<#
.SYNOPSIS
    Builds the release version of Detective: Native AOT, self-contained, English only, unused runtime parts removed.
.DESCRIPTION
    Output: publish\Detective\ (run Detective.exe from there) and publish\Detective-win-x64.zip.
    Builds into publish\Detective.new and swaps it in only when it's complete, so a failed publish, or
    Detective running from the old folder, leaves the old version whole.
    Uses the Visual Studio 2026 MSBuild on F:. Native AOT links with the MSVC toolchain, which needs
    vswhere.exe on PATH; a VS developer prompt has it, a plain shell doesn't, so it's added here.
#>
$ErrorActionPreference = 'Stop'
$msbuild = 'F:\Program Files\Microsoft Visual Studio\18\Community\MSBuild\Current\Bin\amd64\MSBuild.exe'
$env:PATH = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer;$env:PATH"

$root = $PSScriptRoot
$out = Join-Path $root 'publish\Detective'
$zip = Join-Path $root 'publish\Detective-win-x64.zip'
$new = "$out.new"
$old = "$out.old"
foreach ($dir in $new, $old) { if (Test-Path $dir) { Remove-Item $dir -Recurse -Force } }

& $msbuild (Join-Path $root 'src\Detective\Detective.csproj') -restore -t:Publish `
    -p:Configuration=Release -p:Platform=x64 "-p:PublishDir=$new\" -v:m -nologo
if ($LASTEXITCODE -ne 0) { throw "Publish failed (exit $LASTEXITCODE)" }

# Without these the app crashes at startup (0x80073B01) or loses its icon and flyout backgrounds.
foreach ($file in 'Detective.exe', 'en-us\Microsoft.ui.xaml.dll.mui', 'Assets\Detective.ico', 'Microsoft.UI.Xaml\Assets') {
    if (-not (Test-Path (Join-Path $new $file))) { throw "Publish is incomplete: $file is missing from $new" }
}

# Windows won't rename a folder whose files are in use, so this either moves all of it or nothing.
if (Test-Path $out) {
    try { [IO.Directory]::Move($out, $old) }
    catch { throw "Can't replace $out. Close Detective and run this again. ($($_.Exception.Message))" }
}
try { [IO.Directory]::Move($new, $out) }
catch {
    if (Test-Path $old) { [IO.Directory]::Move($old, $out) }
    throw
}
if (Test-Path $old) { Remove-Item $old -Recurse -Force }

if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path "$out\*" -DestinationPath $zip -CompressionLevel Optimal

$files = Get-ChildItem $out -Recurse -File
"{0} files, {1:N1} MB -> {2}" -f $files.Count, (($files | Measure-Object Length -Sum).Sum / 1MB), $out
"zip: {0:N1} MB -> {1}" -f ((Get-Item $zip).Length / 1MB), $zip
