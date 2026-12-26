# Applies this theme (settings in look.json) to a folder of photos. Originals are never changed.
param([Parameter(Mandatory=$true)][string]$In,[string]$Out,[string[]]$Only,[int]$AtOnce=3,[ValidateRange(1,100)][int]$Strength=100,[string]$One)
$cli='C:\Program Files\ArtCraft\PhotoCraft\photocraft-cli.exe'
# Photo types: ordinary, other pictures, and camera RAW
$kinds='jpg jpeg jpe jfif png tif tiff','bmp dib gif webp heic heif hif avif jxl jxr wdp jp2 j2c tga dds dpx exr hdr ppm pgm pbm pcx qoi psd psb pcraft','3fr arw cr2 cr3 crw dcr dng erf fff iiq kdc mef mos mrw nef nrw orf pef raf rw2 rwl sr2 srf srw x3f'
$types='^\.('+(($kinds -join ' ') -replace ' ','|')+')$'; $ordinary='^\.('+($kinds[0] -replace ' ','|')+')$'

# The edited copy keeps the photo's name. If DSC_1.JPG and DSC_1.NEF are together, the second becomes DSC_1_NEF.jpg
function Get-OutName($path){
  $f=Get-Item -LiteralPath $path
  $same=@(Get-ChildItem -LiteralPath $f.DirectoryName -File | Where-Object { $_.BaseName -eq $f.BaseName -and $_.Extension -match $types } | Sort-Object @{Expression={$_.Extension -notmatch '^\.jpe?g$'}},Extension)
  if($same.Count -lt 2 -or $same[0].Name -eq $f.Name){ $f.BaseName } else { $f.BaseName+'_'+$f.Extension.TrimStart('.').ToUpper() } }
# RAW and other special types are first opened as a 16-bit picture to edit, plus a plain JPG to measure.
# PhotoCraft opens them; for types it cannot open, Windows is tried.
function Open-Special($path){
  $tmp=Join-Path ([IO.Path]::GetTempPath()) ('photo_'+[guid]::NewGuid().ToString('N')); $r=@{Edit="$tmp.tif";Look="$tmp.jpg"}
  $said=& $cli run $path --cmd image.mode.rgb --cmd image.mode.bits16 --out $r.Edit 2>&1
  if(-not (Test-Path $r.Edit)){
    try{
      Add-Type -AssemblyName PresentationCore,WindowsBase
      $s=[IO.File]::OpenRead($path)
      try{ $pic=[Windows.Media.Imaging.BitmapDecoder]::Create($s,'None','OnLoad').Frames[0] } finally { $s.Dispose() }
      $e=New-Object Windows.Media.Imaging.TiffBitmapEncoder; $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create((New-Object Windows.Media.Imaging.FormatConvertedBitmap $pic,([Windows.Media.PixelFormats]::Rgb48),$null,0)))
      $s=[IO.File]::Create($r.Edit); try{ $e.Save($s) } finally { $s.Dispose() }
    } catch { Remove-Item $r.Edit -ErrorAction SilentlyContinue; throw "PhotoCraft and Windows could not open this file. $(($said | Where-Object {"$_" -match 'error:'} | Select-Object -First 1) -replace '^.*?error: ','')" } }
  $said=& $cli run $r.Edit --cmd image.mode.bits8 --out $r.Look --quality 95 2>&1
  if(-not (Test-Path $r.Look)){ Remove-Item $r.Edit -ErrorAction SilentlyContinue; throw 'This photo could not be prepared for editing.' }
  $r }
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
  $name=Get-OutName $One; $dest=Join-Path $Out "$name.jpg"; $look=$One; $temp=$null
  if([IO.Path]::GetExtension($One) -notmatch $ordinary){
    try{ $temp=Open-Special $One }catch{ "FAILED  $name  $($_.Exception.Message)"; return }
    $One=$temp.Edit; $look=$temp.Look }
  # Measure the photo: middle brightness and share of near-white pixels
  $img=[Drawing.Image]::FromFile($look); $long=[Math]::Max($img.Width,$img.Height)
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
  if($temp){ Remove-Item $temp.Edit,$temp.Look -ErrorAction SilentlyContinue }
  return
}

$In=(Resolve-Path $In).Path
if(-not $Out){ $Out=Join-Path $In ($title+$(if($Strength -lt 100){" $Strength"})) }
if($Out.TrimEnd('\') -eq $In.TrimEnd('\')){ throw 'Choose a different output folder, so your originals stay safe.' }
New-Item -ItemType Directory -Force $Out | Out-Null
# Photos already edited are skipped, so a stopped batch can be started again
$todo=@(Get-ChildItem $In -File | Where-Object {$_.Extension -match $types -and (-not $Only -or $Only -contains $_.BaseName -or $Only -contains $_.Name) -and -not (Test-Path -LiteralPath (Join-Path $Out ((Get-OutName $_.FullName)+'.jpg')))})
"${title}: $($todo.Count) photos to edit   Saving to: $Out"
$jobs=@(); $done=0
foreach($p in $todo){
  while(@($jobs | Where-Object State -eq 'Running').Count -ge $AtOnce){ Start-Sleep -Milliseconds 200 }
  foreach($j in @($jobs | Where-Object State -ne 'Running')){ $done++; "[$done/$($todo.Count)] $(Receive-Job $j)"; Remove-Job $j; $jobs=@($jobs | Where-Object Id -ne $j.Id) }
  $jobs+=Start-Job -ArgumentList $PSCommandPath,$p.FullName,$Out,$Strength { param($me,$f,$o,$st) & $me -In $o -One $f -Out $o -Strength $st }
}
foreach($j in $jobs){ $r=Receive-Job $j -Wait; $done++; "[$done/$($todo.Count)] $r"; Remove-Job $j }
'Finished.'
