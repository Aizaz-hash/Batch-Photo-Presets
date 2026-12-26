# Previews every theme on one of your photos, then applies the one you choose. Originals are never changed.
# Give it a photo folder, or one or more photos from the same folder.
[CmdletBinding(PositionalBinding=$false)]
param([Parameter(ValueFromRemainingArguments=$true)][string[]]$Photos,[int]$AtOnce=3,[switch]$NoOpen)
Add-Type -AssemblyName System.Drawing
$cli='C:\Program Files\ArtCraft\PhotoCraft\photocraft-cli.exe'
# Photo types: ordinary, other pictures, and camera RAW
$kinds='jpg jpeg jpe jfif png tif tiff','bmp dib gif webp heic heif hif avif jxl jxr wdp jp2 j2c tga dds dpx exr hdr ppm pgm pbm pcx qoi psd psb pcraft','3fr arw cr2 cr3 crw dcr dng erf fff iiq kdc mef mos mrw nef nrw orf pef raf rw2 rwl sr2 srf srw x3f'
$types='^\.('+(($kinds -join ' ') -replace ' ','|')+')$'; $ordinary='^\.('+($kinds[0] -replace ' ','|')+')$'
if(-not $Photos){ $Photos=@((Read-Host 'Photo folder or photo').Trim('" ')) }
$items=@(Get-Item -LiteralPath $Photos -ErrorAction SilentlyContinue)
if(-not $items.Count){ 'That folder or photo was not found.'; exit 1 }
if($items[0].PSIsContainer){ $folder=$items[0].FullName; $list=@(Get-ChildItem -LiteralPath $folder -File | Where-Object Extension -match $types); $only=$null }
else {
  $list=@($items | Where-Object {-not $_.PSIsContainer -and $_.Extension -match $types}); $folder=$items[0].DirectoryName
  if(@($list | Where-Object DirectoryName -ne $folder).Count){ 'Please choose photos from one folder at a time.'; exit 1 }
  $only=@($list | ForEach-Object Name) }
if(-not $list.Count){ 'No photos found there.'; exit 1 }

# Every "... Theme" folder next to this file
$themes=@(Get-ChildItem -LiteralPath $PSScriptRoot -Directory -Filter '* Theme' | ForEach-Object {
  $s=@(Get-ChildItem -LiteralPath $_.FullName -File -Filter 'Apply-*.ps1')[0]
  if($s){ [pscustomobject]@{ Name=$_.Name -replace ' Theme$',''; Script=$s.FullName } } })
if(-not $themes.Count){ 'No theme folders found next to this file.'; exit 1 }

$work=Join-Path ([IO.Path]::GetTempPath()) 'PhotoThemes'; New-Item -ItemType Directory -Force $work | Out-Null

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
function Open-Upright($path){
  $i=[Drawing.Image]::FromFile($path)
  if($i.PropertyIdList -contains 274){ $turn=@{2='RotateNoneFlipX';3='Rotate180FlipNone';4='Rotate180FlipX';5='Rotate90FlipX';6='Rotate90FlipNone';7='Rotate270FlipX';8='Rotate270FlipNone'}[[int]$i.GetPropertyItem(274).Value[0]]
    if($turn){ $i.RotateFlip($turn) } }
  $i }

# Makes one numbered picture showing the photo in every theme
function New-Preview($photo){
  $run=Join-Path $work ([guid]::NewGuid().ToString('N')); New-Item -ItemType Directory $run | Out-Null
  $special=$null; $from=$photo.FullName; if($photo.Extension -notmatch $ordinary){ $special=Open-Special $from; $from=$special.Look }
  $i=Open-Upright $from; $k=[Math]::Min(1.0,1000/[Math]::Max($i.Width,$i.Height)); $small=Join-Path $run 'photo.png'
  $b=New-Object Drawing.Bitmap $i,([int]($i.Width*$k)),([int]($i.Height*$k)); $b.Save($small,[Drawing.Imaging.ImageFormat]::Png); $b.Dispose(); $i.Dispose(); if($special){ Remove-Item $special.Edit,$special.Look -ErrorAction SilentlyContinue }
  # Four workers share the themes between them
  $jobs=0..3 | ForEach-Object { $w=$_; $mine=@(for($n=$w;$n -lt $themes.Count;$n+=4){ "$n|$($themes[$n].Script)" })
    if($mine.Count){ Start-Job -ArgumentList $small,$run,$mine { param($small,$run,$mine)
      foreach($m in $mine){ $n,$s=$m -split '\|',2; $o=Join-Path $run $n; New-Item -ItemType Directory $o | Out-Null; & $s -In $o -One $small -Out $o | Out-Null } } } }
  $jobs | Wait-Job | Remove-Job
  $src=[Drawing.Image]::FromFile($small); $tw=if($src.Width -ge $src.Height){380}else{270}; $th=[int]($src.Height*$tw/$src.Width); $src.Dispose()
  $cols=5; $rows=[Math]::Ceiling(($themes.Count+1)/$cols); $cw=$tw+10; $ch=$th+38
  $sheet=New-Object Drawing.Bitmap ([int]($cols*$cw+10)),([int]($rows*$ch+10)); $g=[Drawing.Graphics]::FromImage($sheet)
  $g.InterpolationMode='HighQualityBicubic'; $g.TextRenderingHint='AntiAlias'; $g.Clear([Drawing.Color]::White)
  $font=New-Object Drawing.Font 'Segoe UI',13,([Drawing.FontStyle]::Bold)
  for($c=0;$c -le $themes.Count;$c++){
    $x=10+($c%$cols)*$cw; $y=5+[Math]::Floor($c/$cols)*$ch
    if($c){ $label="$c  $($themes[$c-1].Name)"; $file=Join-Path $run "$($c-1)\photo.jpg" } else { $label='Original'; $file=$small }
    $g.DrawString($label,$font,[Drawing.Brushes]::Black,[single]$x,[single]$y)
    if(Test-Path $file){ $p=[Drawing.Image]::FromFile($file); $g.DrawImage($p,[int]$x,[int]($y+30),$tw,$th); $p.Dispose() }
    else { $g.FillRectangle([Drawing.Brushes]::Gainsboro,[int]$x,[int]($y+30),$tw,$th)
      $g.DrawString('Preview failed',$font,[Drawing.Brushes]::DimGray,[single]($x+8),[single]($y+40)) } }
  $g.Dispose(); $out=Join-Path $work 'Theme preview.jpg'; $sheet.Save($out,[Drawing.Imaging.ImageFormat]::Jpeg); $sheet.Dispose()
  Remove-Item -LiteralPath $run -Recurse -Force
  $out }

"$($list.Count) photo(s) in $folder"
$at=[int][Math]::Floor($list.Count/2); $show=$true
while($true){
  if($show){
    "`nMaking a preview with $($list[$at].Name) ..."
    try{ $preview=New-Preview $list[$at]; "Preview: $preview"; if(-not $NoOpen){ Start-Process -FilePath $preview } }catch{ "No preview: $($_.Exception.Message)" }
    $show=$false }
  ''; for($n=0;$n -lt $themes.Count;$n++){ '{0,3}  {1}' -f ($n+1),$themes[$n].Name }
  $pick="$(Read-Host "`nTheme number (N = preview another photo, Enter = finish)")".Trim()
  if($pick -eq '' -or $pick -eq 'q'){ break }
  if($pick -eq 'n'){ $at=($at+1)%$list.Count; $show=$true; continue }
  $num=0; if(-not [int]::TryParse($pick,[ref]$num) -or $num -lt 1 -or $num -gt $themes.Count){ "Please type a number from 1 to $($themes.Count)."; continue }
  $theme=$themes[$num-1]; $strength=0
  while($strength -lt 1 -or $strength -gt 100){
    $typed="$(Read-Host 'Strength from 1 to 100 (Enter = 100)')".Trim('% ')
    if($typed -eq ''){ $strength=100 } elseif(-not [int]::TryParse($typed,[ref]$strength)){ $strength=0 }
    if($strength -lt 1 -or $strength -gt 100){ 'Please type a number from 1 to 100.' } }
  "`nApplying $($theme.Name) at $strength%"
  $go=@{ In=$folder; Strength=$strength; AtOnce=$AtOnce }; if($only){ $go.Only=$only }
  & $theme.Script @go | Tee-Object -Variable log
  $saved=[regex]::Match(($log -join "`n"),'Saving to: (.+)').Groups[1].Value.Trim()
  if($saved -and -not $NoOpen){ Start-Process -FilePath explorer.exe -ArgumentList "`"$saved`"" }
}
