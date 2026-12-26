# Applies this theme (settings in look.json) to a folder of photos. Originals are never changed.
param([Parameter(Mandatory=$true)][string]$In,[string]$Out,[string[]]$Only,[int]$AtOnce=3,[ValidateRange(1,100)][int]$Strength=100,[string]$One)
$cli='C:\Program Files\ArtCraft\PhotoCraft\photocraft-cli.exe'
function Esc($j){ $j.Replace(' ','\u0020').Replace('"','\"') }
# Below 100% strength, the untouched original is laid over the finished edit
function Get-Blend($photo){
  if($Strength -ge 100){ return }
  $place=(@{path=$photo;smartObject=$false} | ConvertTo-Json -Compress).Replace(' ','\u0020').Replace('"','\"')
  $see=(@{opacity=(100-$Strength)/100} | ConvertTo-Json -Compress).Replace('"','\"')
  '--cmd','select.deselect','--cmd','layer.flattenImage','--cmd','file.placeEmbedded','--params',$place,'--cmd','layer.setProps','--params',$see
}
function Limit($v,$lo,$hi){ [Math]::Max($lo,[Math]::Min($hi,$v)) }
$Theme=$PSScriptRoot; $title=(Split-Path $Theme -Leaf) -replace ' Theme$',''

# Edits a single photo (used by the batch below)
if($One){
  Add-Type -AssemblyName System.Drawing
  $name=[IO.Path]::GetFileNameWithoutExtension($One); $dest=Join-Path $Out "$name.jpg"
  # Measure the photo: middle brightness and share of near-white pixels
  $img=[Drawing.Image]::FromFile($One); $long=[Math]::Max($img.Width,$img.Height)
  $b=New-Object Drawing.Bitmap 72,48; $g=[Drawing.Graphics]::FromImage($b); $g.InterpolationMode='HighQualityBicubic'; $g.DrawImage($img,0,0,72,48); $g.Dispose(); $img.Dispose()
  $v=New-Object 'System.Collections.Generic.List[double]'
  for($y=1;$y -lt 47;$y++){ for($x=1;$x -lt 71;$x++){ $p=$b.GetPixel($x,$y); $v.Add(0.299*$p.R+0.587*$p.G+0.114*$p.B) } }
  $b.Dispose(); $v.Sort(); $median=$v[[int]($v.Count/2)]; $hot=Limit ((@($v|Where-Object{$_ -gt 225}).Count/$v.Count)/0.22) 0 1
  # Dark photos get a small lift, bright ones a small cut; blown-out skies get extra highlight control
  $lift=Limit (0.4*[Math]::Log(115/[Math]::Max($median,1),2)) -0.15 0.3
  $a=@('run',$One)
  foreach($st in (Get-Content (Join-Path $Theme 'look.json') -Raw | ConvertFrom-Json)){
    $q=$st[1]
    if($st[0] -eq 'filter.cameraRaw'){
      $q.exposure=[Math]::Round($q.exposure+$lift,2); $q.highlights=[int](Limit ($q.highlights-30*$hot) -100 100) }
    if($st[0] -eq 'filter.blur.gaussianBlur'){ $q.radius=[Math]::Round([Math]::Max(0.5,$q.radius*$long/4496),1) }
    $a+='--cmd',$st[0],'--params',(Esc ($q | ConvertTo-Json -Compress -Depth 9)) }
  $a+=Get-Blend $One; $a+='--out',$dest,'--quality','95'
  $log=& $cli @a 2>&1
  if($LASTEXITCODE -eq 0 -and (Test-Path $dest)){ "OK      $name" } else { "FAILED  $name  $($log | Select-Object -Last 2)" }
  return
}

$In=(Resolve-Path $In).Path
if(-not $Out){ $Out=Join-Path $In ($title+$(if($Strength -lt 100){" $Strength"})) }
if($Out.TrimEnd('\') -eq $In.TrimEnd('\')){ throw 'Choose a different output folder, so your originals stay safe.' }
New-Item -ItemType Directory -Force $Out | Out-Null
# Photos already edited are skipped, so a stopped batch can be started again
$todo=@(Get-ChildItem $In -File | Where-Object {$_.Extension -match '^\.(jpe?g|png|tiff?)$' -and (-not $Only -or $Only -contains $_.BaseName) -and -not (Test-Path (Join-Path $Out ($_.BaseName+'.jpg')))})
"${title}: $($todo.Count) photos to edit   Saving to: $Out"
$jobs=@(); $done=0
foreach($p in $todo){
  while(@($jobs | Where-Object State -eq 'Running').Count -ge $AtOnce){ Start-Sleep -Milliseconds 200 }
  foreach($j in @($jobs | Where-Object State -ne 'Running')){ $done++; "[$done/$($todo.Count)] $(Receive-Job $j)"; Remove-Job $j; $jobs=@($jobs | Where-Object Id -ne $j.Id) }
  $jobs+=Start-Job -ArgumentList $PSCommandPath,$p.FullName,$Out,$Strength { param($me,$f,$o,$st) & $me -In $o -One $f -Out $o -Strength $st }
}
foreach($j in $jobs){ $r=Receive-Job $j -Wait; $done++; "[$done/$($todo.Count)] $r"; Remove-Job $j }
'Finished.'
