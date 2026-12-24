param([Parameter(Mandatory=$true)][string]$ModsFolder)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $ModsFolder).Path
if (!(Test-Path -LiteralPath (Join-Path $root 'ViceHook.dll')) -or !(Test-Path -LiteralPath (Join-Path $root 'ViceMenu.asi'))) { throw 'Select an existing mods folder containing ViceHook.dll and ViceMenu.asi (0.31.0 or newer).' }
$target=Join-Path $root 'scripts\ibra-nightlife'
$source=Join-Path $PSScriptRoot 'scripts\ibra-nightlife'
if (!(Test-Path -LiteralPath (Join-Path $source 'main.lua'))) { throw 'Extract all the files first.' }
New-Item -ItemType Directory -Path $target -Force | Out-Null
$real=(Resolve-Path -LiteralPath $target).Path
if ($real -ne $target -or (Get-Item -LiteralPath $target).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected install path; no files copied.' }
foreach($name in @('main.lua','manifest.ini')) {Copy-Item -LiteralPath (Join-Path $source $name) -Destination (Join-Path $target $name) -Force}
New-Item -ItemType Directory -Path (Join-Path $target 'voice') -Force | Out-Null
if ((Get-Item -LiteralPath (Join-Path $target 'voice')).Attributes -band [IO.FileAttributes]::ReparsePoint) {throw 'Unexpected voice folder.'}
Get-ChildItem -LiteralPath (Join-Path $source 'voice') -File -Filter '*.mp3'|ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination (Join-Path (Join-Path $target 'voice') $_.Name) -Force }
# Install optional sports folders without copying persistent stores or the separate F4 trainer.
foreach($id in @('ibra-racing','ibra-parkour','ibra-carball')){
 $src=Join-Path (Join-Path $PSScriptRoot 'scripts') $id
 if(!(Test-Path -LiteralPath (Join-Path $src 'main.lua'))){ continue }
 $dst=Join-Path (Join-Path $root 'scripts') $id
 New-Item -ItemType Directory -Path $dst -Force|Out-Null
 if((Get-Item -LiteralPath $dst).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unexpected arena folder'}
 foreach($f in Get-ChildItem -LiteralPath $src -File){
  if($f.Name -eq 'manifest.ini' -or $f.Extension -eq '.lua'){Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $dst $f.Name) -Force}
 }
}
Write-Host 'IBRA NIGHTLIFE files copied. Existing store.json and other mods have not been touched. Test on a backup save first.'
