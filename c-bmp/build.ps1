$ErrorActionPreference = 'Stop'
# Build poem-wallpaper-c-bmp.exe (freestanding x64 C, /NODEFAULTLIB, no CRT, 24-bit BMP)
$here = $PSScriptRoot
$exe = Join-Path $here 'poem-wallpaper-c-bmp.exe'
$obj = Join-Path $here 'tiny-bmp.obj'

$cl = (Get-Command cl.exe -ErrorAction SilentlyContinue).Source
$link = (Get-Command link.exe -ErrorAction SilentlyContinue).Source
if (-not $cl) {
    $pf86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
    $pf = [Environment]::GetEnvironmentVariable('ProgramFiles')
    $vswhere = Join-Path $pf86 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path $vswhere)) { $vswhere = Join-Path $pf 'Microsoft Visual Studio\Installer\vswhere.exe' }
    if (Test-Path $vswhere) {
        $vsPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
        if ($vsPath) {
            $vcRoot = Get-ChildItem (Join-Path $vsPath 'VC\Tools\MSVC') | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName
            $cl = Join-Path $vcRoot 'bin\Hostx64\x64\cl.exe'
            $link = Join-Path $vcRoot 'bin\Hostx64\x64\link.exe'
            $sdkInc = Join-Path $pf86 'Windows Kits\10\Include'
            $sdkLib = Join-Path $pf86 'Windows Kits\10\Lib'
            $sdkVer = (Get-ChildItem $sdkInc | Sort-Object Name -Descending | Select-Object -First 1).Name
            $env:INCLUDE = (Join-Path $vcRoot 'include') + ';' + (Join-Path $sdkInc (Join-Path $sdkVer 'ucrt')) + ';' + (Join-Path $sdkInc (Join-Path $sdkVer 'um')) + ';' + (Join-Path $sdkInc (Join-Path $sdkVer 'shared'))
            $env:LIB = (Join-Path $vcRoot 'lib\x64') + ';' + (Join-Path $sdkLib (Join-Path $sdkVer 'ucrt\x64')) + ';' + (Join-Path $sdkLib (Join-Path $sdkVer 'um\x64'))
        }
    }
}
if (-not $cl) { throw 'MSVC cl.exe not found. Install Visual Studio Build Tools or run build.bat inside "x64 Native Tools Command Prompt".' }

Push-Location $here
try {
    $cflags = @('/nologo','/c','/std:c11','/O1','/GL','/GS-','/Gy','/Gw','/GR-','/EHs-c-','/Gs1048576','/utf-8','/DNI=__declspec(noinline)','/D_CRT_SECURE_NO_WARNINGS','tiny-bmp.c',"/Fo$obj")
    & $cl @cflags
    if ($LASTEXITCODE -ne 0) { throw "cl.exe failed ($LASTEXITCODE)" }
    $lflags = @('/NOLOGO','/NODEFAULTLIB','/SUBSYSTEM:WINDOWS','/ENTRY:start','/OPT:REF','/OPT:ICF','/LTCG','/INCREMENTAL:NO',
                '/MERGE:.rdata=.text','/MERGE:.pdata=.text',"/OUT:$exe",$obj,'kernel32.lib','user32.lib','gdi32.lib','advapi32.lib')
    & $link @lflags
    if ($LASTEXITCODE -ne 0) { throw "link.exe failed ($LASTEXITCODE)" }
    Write-Output ("Built " + $exe + " : " + (Get-Item $exe).Length + " bytes")
} finally {
    Pop-Location
    Remove-Item $obj -ErrorAction SilentlyContinue
}
