# Golden Wedding theme: natural people, golden background. Originals are never changed.
param([Parameter(Mandatory=$true)][string]$In,[string]$Out,[string[]]$Only,[int]$AtOnce=3,[string]$One,[switch]$ShowSelection)
$cli='C:\Program Files\ArtCraft\PhotoCraft\photocraft-cli.exe'
function Esc($j){ $j.Replace('"','\"') }

# Edits a single photo (used by the batch below)
if($One){
  $name=[IO.Path]::GetFileNameWithoutExtension($One); $dest=Join-Path $Out "$name.jpg"
  $found=(& $cli run $One --cmd image.detectFaces 2>$null | ConvertFrom-Json).result.faces
  $info=& $cli info $One 2>$null | ConvertFrom-Json
  $faces=@($found | Where-Object {$_.score -ge 0.6})
  $big=($faces | ForEach-Object {$_.rect[3]} | Measure-Object -Maximum).Maximum
  $faces=@($faces | Where-Object {$_.rect[3] -ge 0.5*$big})
  if(-not $faces.Count){ "NO FACE  $name (skipped: select the person by hand)"; return }
  $a=@('run',$One); $mode='replace'
  foreach($f in $faces){
    $x,$y,$w,$h=$f.rect
    # body, wide body (sleeves), head
    foreach($b in @(-1.3,2.3,-0.35,99),@(-2.0,3.0,-0.35,99),@(-0.35,1.35,-0.45,1.3)){
      $x0=[Math]::Max(0,[int]($x+$b[0]*$w)); $x1=[Math]::Min($info.width,[int]($x+$b[1]*$w))
      $y0=[Math]::Max(0,[int]($y+$b[2]*$h)); $y1=[Math]::Min($info.height,[int]($y+$b[3]*$h))
      $a+='--cmd','select.object','--params',(Esc "{`"rect`":[$x0,$y0,$($x1-$x0),$($y1-$y0)],`"mode`":`"$mode`"}"); $mode='add' } }
  if($ShowSelection){ $a+='--cmd','select.inverse','--cmd','layer.newAdjustmentLayer.exposure','--params',(Esc '{"exposure":-5}') }
  else {
    $steps=Get-Content (Join-Path $PSScriptRoot 'Golden Wedding.json') -Raw | ConvertFrom-Json
    foreach($st in $steps){ $a+='--cmd',$st[0],'--params',(Esc ($st[1] | ConvertTo-Json -Compress -Depth 9)) } }
  $a+='--out',$dest,'--quality','95'
  $log=& $cli @a 2>&1
  if($LASTEXITCODE -eq 0 -and (Test-Path $dest)){ "OK       $name  (people: $($faces.Count))" }
  else { "FAILED   $name  $($log | Select-Object -Last 2)" }
  return
}

$In=(Resolve-Path $In).Path
if(-not $Out){ $Out=Join-Path $In 'Golden Wedding' }
if($Out.TrimEnd('\') -eq $In.TrimEnd('\')){ throw 'Choose a different output folder, so your originals stay safe.' }
New-Item -ItemType Directory -Force $Out | Out-Null
# Photos already edited are skipped, so a stopped batch can be started again
$todo=@(Get-ChildItem $In -File | Where-Object {$_.Extension -match '^\.(jpe?g|png|tiff?)$' -and (-not $Only -or $Only -contains $_.BaseName) -and -not (Test-Path (Join-Path $Out ($_.BaseName+'.jpg')))})
"Photos to edit: $($todo.Count)   Saving to: $Out"
$jobs=@(); $done=0
foreach($p in $todo){
  while(@($jobs | Where-Object State -eq 'Running').Count -ge $AtOnce){ Start-Sleep -Milliseconds 300 }
  foreach($j in @($jobs | Where-Object State -ne 'Running')){ $done++; "[$done/$($todo.Count)] $(Receive-Job $j)"; Remove-Job $j; $jobs=@($jobs | Where-Object Id -ne $j.Id) }
  $jobs+=Start-Job -ArgumentList $PSCommandPath,$p.FullName,$Out,$ShowSelection.IsPresent { param($me,$f,$o,$sh) & $me -In $o -One $f -Out $o -ShowSelection:$sh }
}
foreach($j in $jobs){ $r=Receive-Job $j -Wait; $done++; "[$done/$($todo.Count)] $r"; Remove-Job $j }
'Finished.'
