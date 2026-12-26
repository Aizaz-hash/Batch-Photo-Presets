# Cinematic Landscape theme. Originals are never changed; nothing is added to or removed from a photo.
param([Parameter(Mandatory=$true)][string]$In,[string]$Out,[string[]]$Only,[int]$AtOnce=3,[string]$One)
$cli='C:\Program Files\ArtCraft\PhotoCraft\photocraft-cli.exe'
function Esc($j){ $j.Replace(' ','\u0020').Replace('"','\"') }

# Edits a single photo (used by the batch below)
if($One){
  $name=[IO.Path]::GetFileNameWithoutExtension($One); $dest=Join-Path $Out "$name.jpg"
  # Measure brightness on a tiny copy, so dark photos are lifted and bright ones are left alone
  Add-Type -AssemblyName System.Drawing
  $img=[Drawing.Image]::FromFile($One); $tiny=New-Object Drawing.Bitmap 48,48
  $g=[Drawing.Graphics]::FromImage($tiny); $g.InterpolationMode='HighQualityBilinear'; $g.DrawImage($img,0,0,48,48); $g.Dispose(); $img.Dispose()
  $sum=0.0; for($y=0;$y -lt 48;$y++){ for($x=0;$x -lt 48;$x++){ $p=$tiny.GetPixel($x,$y); $sum+=0.299*$p.R+0.587*$p.G+0.114*$p.B } }; $tiny.Dispose()
  $mean=$sum/2304
  $lift=[Math]::Round([Math]::Max(-0.15,[Math]::Min(0.55,0.9*[Math]::Log(118/$mean,2))),2)
  $steps=Get-Content (Join-Path $PSScriptRoot 'Cinematic Landscape.json') -Raw | ConvertFrom-Json
  $a=@('run',$One)
  foreach($st in $steps){
    if($st[0] -eq 'filter.cameraRaw'){ $st[1].exposure=[Math]::Round($st[1].exposure+$lift,2) }
    $a+='--cmd',$st[0],'--params',(Esc ($st[1] | ConvertTo-Json -Compress -Depth 9)) }
  $a+='--out',$dest,'--quality','95'
  $log=& $cli @a 2>&1
  if($LASTEXITCODE -eq 0 -and (Test-Path $dest)){ "OK       $name  (brightness $([int]$mean), exposure $lift)" }
  else { "FAILED   $name  $($log | Select-Object -Last 2)" }
  return
}

$In=(Resolve-Path $In).Path
if(-not $Out){ $Out=Join-Path $In 'Cinematic Landscape' }
if($Out.TrimEnd('\') -eq $In.TrimEnd('\')){ throw 'Choose a different output folder, so your originals stay safe.' }
New-Item -ItemType Directory -Force $Out | Out-Null
# Photos already edited are skipped, so a stopped batch can be started again
$todo=@(Get-ChildItem $In -File | Where-Object {$_.Extension -match '^\.(jpe?g|png|tiff?)$' -and (-not $Only -or $Only -contains $_.BaseName) -and -not (Test-Path (Join-Path $Out ($_.BaseName+'.jpg')))})
"Photos to edit: $($todo.Count)   Saving to: $Out"
$jobs=@(); $done=0
foreach($p in $todo){
  while(@($jobs | Where-Object State -eq 'Running').Count -ge $AtOnce){ Start-Sleep -Milliseconds 200 }
  foreach($j in @($jobs | Where-Object State -ne 'Running')){ $done++; "[$done/$($todo.Count)] $(Receive-Job $j)"; Remove-Job $j; $jobs=@($jobs | Where-Object Id -ne $j.Id) }
  $jobs+=Start-Job -ArgumentList $PSCommandPath,$p.FullName,$Out { param($me,$f,$o) & $me -In $o -One $f -Out $o }
}
foreach($j in $jobs){ $r=Receive-Job $j -Wait; $done++; "[$done/$($todo.Count)] $r"; Remove-Job $j }
'Finished.'
