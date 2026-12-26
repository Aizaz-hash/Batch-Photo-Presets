# Adaptive landscape theme. Originals are never changed; nothing is added to or removed from a photo.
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

# Brightness facts about a photo: median, share of near-white pixels, share of very dark pixels
function Measure-Light($path){
  $img=[Drawing.Image]::FromFile($path); $b=New-Object Drawing.Bitmap 120,80
  $g=[Drawing.Graphics]::FromImage($b); $g.InterpolationMode='HighQualityBicubic'; $g.DrawImage($img,0,0,120,80); $g.Dispose(); $img.Dispose()
  $v=New-Object 'System.Collections.Generic.List[double]'
  for($y=1;$y -lt 79;$y++){ for($x=1;$x -lt 119;$x++){ $p=$b.GetPixel($x,$y); $v.Add(0.299*$p.R+0.587*$p.G+0.114*$p.B) } }
  $b.Dispose(); $v.Sort(); $n=$v.Count
  [pscustomobject]@{ Median=$v[[int]($n*0.5)]; Mean=($v|Measure-Object -Average).Average; P95=$v[[int]($n*0.95)]
    Hot=@($v|Where-Object{$_ -gt 225}).Count/$n; Clipped=@($v|Where-Object{$_ -ge 250}).Count/$n; Dark=@($v|Where-Object{$_ -lt 45}).Count/$n }
}

function Get-Steps($m,$exposure){
  # 0 = highlights are fine, 1 = large blown-out areas
  $hot=Limit (($m.Hot/0.22)*0.7+(($m.P95-205)/50)*0.3) 0 1
  # 0 = open shadows, 1 = mostly dark
  $dark=Limit ($m.Dark/0.35) 0 1
  $look=[ordered]@{
    temperature=8; tint=2; exposure=[Math]::Round($exposure,2); contrast=16
    highlights=[int](-15-55*$hot); whites=[int](6-16*$hot); shadows=[int](42+40*$dark); blacks=[int](-10+8*$dark)
    texture=62; clarity=48; dehaze=14; vibrance=16; saturation=2
    # Gradual roll-off: everything below 165 is left alone
    pointCurve=@(@(0,4),@(64,62),@(120,122),@(165,168),@(210,[int](212-7*$hot)),@(238,[int](239-10*$hot)),@(255,[int](254-6*$hot)))
    hslHue=@(4,-6,-22,-30,6,-22,-20,0); hslSat=@(8,24,2,-26,4,-8,-45,-20); hslLum=@(0,8,3,-4,0,-8,0,0)
    gradeShadows=[ordered]@{hue=194;sat=26;lum=0}; gradeMidtones=[ordered]@{hue=30;sat=11;lum=0}; gradeHighlights=[ordered]@{hue=40;sat=[int](12+14*$hot);lum=0}; gradeBlending=45
    sharpenAmount=120; sharpenRadius=1.2; sharpenDetail=55; sharpenMasking=30; noiseLuminance=0; noiseColor=20 }
  ,@(@('image.mode.bits16',@{}),@('filter.cameraRaw',$look),@('image.mode.bits8',@{}))
}
function Invoke-Look($src,$dst,$steps,$blend){
  $a=@('run',$src); foreach($st in $steps){ $a+='--cmd',$st[0],'--params',(Esc ($st[1]|ConvertTo-Json -Compress -Depth 9)) }
  if($blend){ $a+=$blend }; $a+='--out',$dst,'--quality','95'; $script:log=& $cli @a 2>&1; $LASTEXITCODE -eq 0 -and (Test-Path $dst)
}

# Edits a single photo (used by the batch below)
if($One){
  Add-Type -AssemblyName System.Drawing
  $name=[IO.Path]::GetFileNameWithoutExtension($One); $dest=Join-Path $Out "$name.jpg"
  $m=Measure-Light $One
  # Trial run on a small copy, then correct exposure so the photo keeps its original brightness
  $tmp=Join-Path ([IO.Path]::GetTempPath()) ("teal_"+[guid]::NewGuid().ToString('N')); $small="$tmp.png"; $trial="$tmp.jpg"
  $img=[Drawing.Image]::FromFile($One); $k=900/[Math]::Max($img.Width,$img.Height)
  $b=New-Object Drawing.Bitmap $img,([int]($img.Width*$k)),([int]($img.Height*$k)); $b.Save($small,[Drawing.Imaging.ImageFormat]::Png); $b.Dispose(); $img.Dispose()
  $exp=0.12
  if(Invoke-Look $small $trial (Get-Steps $m $exp)){
    $t=Measure-Light $trial
    $goal=$m.Median*(1.07+0.12*(Limit ($m.Dark/0.35) 0 1))
    $exp=Limit ($exp+0.8*[Math]::Log($goal/[Math]::Max($t.Median,1),2)) -0.15 0.6 }
  Remove-Item $small,$trial -ErrorAction SilentlyContinue
  if(Invoke-Look $One $dest (Get-Steps $m $exp) (Get-Blend $One)){
    $r=Measure-Light $dest
    "OK  $name  median $([int]$m.Median)->$([int]$r.Median)  near-white $([int](100*$m.Hot))%->$([int](100*$r.Hot))%  dark $([int](100*$m.Dark))%->$([int](100*$r.Dark))%" }
  else { "FAILED  $name  $($log | Select-Object -Last 2)" }
  return
}

$In=(Resolve-Path $In).Path
if(-not $Out){ $Out=Join-Path $In ('Landscape'+$(if($Strength -lt 100){" $Strength"})) }
if($Out.TrimEnd('\') -eq $In.TrimEnd('\')){ throw 'Choose a different output folder, so your originals stay safe.' }
New-Item -ItemType Directory -Force $Out | Out-Null
# Photos already edited are skipped, so a stopped batch can be started again
$todo=@(Get-ChildItem $In -File | Where-Object {$_.Extension -match '^\.(jpe?g|png|tiff?)$' -and (-not $Only -or $Only -contains $_.BaseName) -and -not (Test-Path (Join-Path $Out ($_.BaseName+'.jpg')))})
"Photos to edit: $($todo.Count)   Saving to: $Out"
$jobs=@(); $done=0
foreach($p in $todo){
  while(@($jobs | Where-Object State -eq 'Running').Count -ge $AtOnce){ Start-Sleep -Milliseconds 200 }
  foreach($j in @($jobs | Where-Object State -ne 'Running')){ $done++; "[$done/$($todo.Count)] $(Receive-Job $j)"; Remove-Job $j; $jobs=@($jobs | Where-Object Id -ne $j.Id) }
  $jobs+=Start-Job -ArgumentList $PSCommandPath,$p.FullName,$Out,$Strength { param($me,$f,$o,$st) & $me -In $o -One $f -Out $o -Strength $st }
}
foreach($j in $jobs){ $r=Receive-Job $j -Wait; $done++; "[$done/$($todo.Count)] $r"; Remove-Job $j }
'Finished.'



