[CmdletBinding()]
param(
 [Parameter(Mandatory=$true,Position=0)][ValidateSet('Status','Profiles','Mods','InstallArchive','Download','InstallUrl','ActivateGame','ActivateProfile')][string]$Command,
 [string]$Game='x4foundations',
 [string]$Profile,
 [string]$Path,
 [string]$Url
)
$ErrorActionPreference='Stop'
$exe='C:\Program Files\Black Tree Gaming Ltd\Vortex\Vortex.exe'
if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Vortex not found.' }
function Safe-Id([string]$Id) {
 if($Id -notmatch '^[A-Za-z0-9_-]{1,100}$'){throw 'Invalid identifier.'}
}
function Read-Vortex([string]$Key) {
 $lines=@(& $exe --get $Key | ForEach-Object{ [string]$_ })
 if($LASTEXITCODE -ne 0){throw "Vortex query failed: $LASTEXITCODE"}
 $prefix=[regex]::Escape($Key)
 $rows=@($lines|Where-Object{$_ -match "^$prefix(?:\.| = )"})
 if(!$rows.Count){throw "No state returned for $Key. If Vortex is open, close it normally and retry."}
 return $rows
}
function Decode([string]$v) {try {return (ConvertFrom-Json -InputObject $v -ErrorAction Stop)}catch{return $null}}
function Scalar([string]$Key) {
 $rows=@(Read-Vortex $Key)
 $line=$rows|Where-Object{ $_.StartsWith("$Key = ") }|Select-Object -First 1
 if($null -eq $line){return $null}
 return (Decode $line.Substring($Key.Length+3))
}
function Get-Profiles {
 $map=@{}
 foreach($line in (Read-Vortex 'persistent.profiles')) {
  if($line -match '^persistent\.profiles\.([A-Za-z0-9_-]+)\.(gameId|name) = (.*)$') {
   $id=$Matches[1];$field=$Matches[2];$v=Decode $Matches[3]
   if(!$map.ContainsKey($id)){$map[$id]=@{id=$id;gameId=$null;name=$null}}
   $map[$id][$field]=$v
  }
 }
 return @($map.Values | ForEach-Object{[pscustomobject]$_} | Sort-Object gameId,name)
}
function Assert-ActiveGame {
 Safe-Id $Game
 $id=Scalar 'settings.profiles.activeProfileId'
 if(!$id){throw 'No active profile; activate the intended game first.'}
 Safe-Id $id
 if((Scalar "persistent.profiles.$id.gameId") -ne $Game){throw 'Active game differs from requested game; activate the intended game/profile first.'}
}
function Invoke-Native([string[]]$Arguments) {
 # Launch the official Vortex executable with individually delimited arguments.
 # The GUI may remain open while Vortex processes the request.
 $psi=[System.Diagnostics.ProcessStartInfo]::new()
 $psi.FileName=$exe
 $psi.UseShellExecute=$false
 $psi.CreateNoWindow=$true
 foreach($arg in $Arguments){$psi.ArgumentList.Add($arg)}
 $p=[System.Diagnostics.Process]::Start($psi)
 [pscustomobject]@{submitted=$true;pid=$p.Id;verified_completion=$false;message='Request handed to Vortex; check its state before assuming completion.'}
 $p.Dispose()
}
switch($Command){
 'Status' {
  $id=Scalar 'settings.profiles.activeProfileId'
  $gameId=$null
  if($id){Safe-Id $id;$gameId=Scalar "persistent.profiles.$id.gameId"}
  [pscustomobject]@{version=(Get-Item -LiteralPath $exe).VersionInfo.ProductVersion;activeProfile=$id;activeGame=$gameId;mode='native-cli';commands=@('Status','Profiles','Mods','InstallArchive','Download','InstallUrl','ActivateGame','ActivateProfile')}
 }
 'Profiles' {Get-Profiles}
 'Mods' {
  Safe-Id $Game
  $root="persistent.mods.$Game";$map=@{}
  foreach($line in (Read-Vortex $root)) {
   if($line -match ('^'+[regex]::Escape($root)+'\.(.+)\.(attributes\.name|attributes\.version|state) = (.*)$')){
    $id=$Matches[1];$field=$Matches[2];$val=Decode $Matches[3]
    if(!$map.ContainsKey($id)){$map[$id]=@{id=$id;name=$null;version=$null;state=$null;enabled=$null}}
    switch($field){'attributes.name'{$map[$id].name=$val};'attributes.version'{$map[$id].version=$val};'state'{$map[$id].state=$val}}
   }
  }
  $matching=@(Get-Profiles | Where-Object{$_.gameId -eq $Game})
  if(!$Profile -and $matching.Count -eq 1){$Profile=$matching[0].id}
  if($Profile){
   Safe-Id $Profile
   if(!($matching|Where-Object{$_.id -eq $Profile})){throw 'Profile is not associated with requested game.'}
   $pr="persistent.profiles.$Profile.modState"
   foreach($line in (Read-Vortex $pr)){
    if($line -match ('^'+[regex]::Escape($pr)+'\.(.+)\.enabled = (true|false)$')){
     $id=$Matches[1];if($map.ContainsKey($id)){$map[$id].enabled=($Matches[2] -eq 'true')}
    }
   }
  }
  [pscustomobject]@{game=$Game;profile=$Profile;profileChoices=$matching;mods=@($map.Values|ForEach-Object{[pscustomobject]$_}|Sort-Object name,id)}
 }
 'InstallArchive' {
  if(!$Path){throw 'Choose an existing local archive.'}
  $f=Get-Item -LiteralPath $Path
  if($f.PSIsContainer -or $f.Extension -notin '.zip','.7z','.rar'){throw 'Expected an existing ZIP, 7z, or RAR archive.'}
  Assert-ActiveGame
  Invoke-Native @('--install-archive',$f.FullName)
 }
 {$_ -in 'Download','InstallUrl'} {
  if(!$Url){throw 'Specify a user-approved download URL.'}
  $uri=[uri]$Url
  if(!$uri.IsAbsoluteUri -or $uri.Scheme -notin @('nxm','https') -or $uri.UserInfo){throw 'Expected an NXM or HTTPS link without embedded credentials.'}
  Assert-ActiveGame
  if($uri.Scheme -eq 'nxm' -and $uri.Host -ne $Game){throw 'NXM link belongs to a different game.'}
  $arg=if($Command -eq 'Download'){'--download'}else{'--install'}
  Invoke-Native @($arg,$uri.AbsoluteUri)
 }
 'ActivateGame' {Safe-Id $Game;Invoke-Native @('--game',$Game)}
 'ActivateProfile' {
  Safe-Id $Profile
  if(!(Get-Profiles|Where-Object{$_.id -eq $Profile})){throw 'Unknown profile.'}
  Invoke-Native @('--profile',$Profile)
 }
}
