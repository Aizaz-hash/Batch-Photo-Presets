# Photo editor window: add photos, select them, apply a theme, preview the result and export.
# All editing and exporting is done by the theme scripts (Apply-*.ps1). Originals are never changed.
# Optional: give it photos or a photo folder to open, and -Out for the export folder.
[CmdletBinding(PositionalBinding=$false)]
param([Parameter(ValueFromRemainingArguments=$true)][string[]]$Photos,[string]$Out,[switch]$NoConsole)
# Started from a console: open the editor again without one, so only the editor window shows.
# "-WindowStyle Hidden" is not enough, because Windows Terminal keeps its window open.
if(-not $NoConsole){
  $list=@($Photos | Where-Object { $_ }); if($Out){ $list=@('-Out',$Out)+$list }
  $quoted=@($list | ForEach-Object { if($_ -eq '-Out'){ $_ } else { '"'+($_ -replace '(\\+)$','$1$1')+'"' } }) -join ' '
  Start-Process conhost.exe "--headless powershell -NoProfile -STA -ExecutionPolicy Bypass -File `"$PSCommandPath`" -NoConsole $quoted"
  exit }
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Windows.Forms
trap { [void][Windows.MessageBox]::Show("$_`n`n$($_.InvocationInfo.PositionMessage)",'Photo editor','OK','Error'); exit 1 }

Add-Type -TypeDefinition @'
using System.ComponentModel;
public class PhotoItem : INotifyPropertyChanged {
  public event PropertyChangedEventHandler PropertyChanged;
  void Tell(string n) { if (PropertyChanged != null) PropertyChanged(this, new PropertyChangedEventArgs(n)); }
  public string Path { get; set; }  public string Folder { get; set; }  public string Name { get; set; }  public string BaseName { get; set; }
  public string State { get; set; }  public string Small { get; set; }  public string Result { get; set; }
  public string Theme { get; set; }  public string Script { get; set; }  public int Strength { get; set; }
  object thumb; public object Thumb { get { return thumb; } set { thumb = value; Tell("Thumb"); } }
  string badge = ""; public string Badge { get { return badge; } set { badge = value; Tell("Badge"); } }
  bool current; public bool IsCurrent { get { return current; } set { current = value; Tell("IsCurrent"); } }
  public override string ToString() { return Name; }
}
'@

[xml]$xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Photo editor" Width="1280" Height="800" MinWidth="980" MinHeight="620" WindowStartupLocation="CenterScreen"
        Background="#1E1E1E" Foreground="#EDEDED" FontFamily="Segoe UI" FontSize="13" AllowDrop="True">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Foreground" Value="#EDEDED"/><Setter Property="Background" Value="#3A3A3A"/><Setter Property="Padding" Value="12,7"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="Transparent" BorderThickness="2" CornerRadius="4" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.85"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#FFFFFF"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="PhotoTile" TargetType="ListBoxItem">
      <Setter Property="Margin" Value="4"/><Setter Property="Cursor" Value="Hand"/><Setter Property="ToolTip" Value="{Binding Path}"/>
      <Setter Property="AutomationProperties.Name" Value="{Binding Name}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem">
        <Border x:Name="frame" Width="128" Background="#2B2B2B" BorderBrush="#2B2B2B" BorderThickness="3" CornerRadius="5">
          <StackPanel>
            <Grid Height="92">
              <Image Source="{Binding Thumb}" Stretch="Uniform" Margin="2"/>
              <Border x:Name="tick" Visibility="Collapsed" Width="24" Height="24" CornerRadius="12" Background="#F0A830" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="4">
                <TextBlock Text="&#x2713;" FontFamily="Segoe UI Symbol" FontWeight="Bold" Foreground="#1E1E1E" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
              <Border x:Name="shown" Visibility="Collapsed" Background="#FFFFFF" CornerRadius="3" HorizontalAlignment="Left" VerticalAlignment="Bottom" Margin="4" Padding="5,1">
                <TextBlock Text="Previewing" FontSize="10.5" FontWeight="SemiBold" Foreground="#1E1E1E"/></Border>
            </Grid>
            <TextBlock Text="{Binding Name}" TextTrimming="CharacterEllipsis" Margin="5,2,5,0" Foreground="#EDEDED"/>
            <TextBlock Text="{Binding Badge}" TextTrimming="CharacterEllipsis" Margin="5,0,5,4" FontSize="11" Foreground="#BDBDBD"/>
          </StackPanel></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="frame" Property="BorderBrush" Value="#707070"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="frame" Property="BorderBrush" Value="#FFFFFF"/></Trigger>
          <DataTrigger Binding="{Binding IsCurrent}" Value="True"><Setter TargetName="shown" Property="Visibility" Value="Visible"/></DataTrigger>
          <Trigger Property="IsSelected" Value="True"><Setter TargetName="frame" Property="BorderBrush" Value="#F0A830"/><Setter TargetName="frame" Property="Background" Value="#43361F"/><Setter TargetName="tick" Property="Visibility" Value="Visible"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="ThemeRow" TargetType="ListBoxItem">
      <Setter Property="Foreground" Value="#EDEDED"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem">
        <Border x:Name="r" Background="Transparent" CornerRadius="3" Padding="9,5"><ContentPresenter/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="r" Property="Background" Value="#333333"/></Trigger>
          <Trigger Property="IsSelected" Value="True"><Setter TargetName="r" Property="Background" Value="#F0A830"/><Setter Property="Foreground" Value="#1E1E1E"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <Grid Margin="12">
    <Grid.ColumnDefinitions><ColumnDefinition Width="304"/><ColumnDefinition Width="*"/><ColumnDefinition Width="250"/></Grid.ColumnDefinitions>
    <Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>

    <DockPanel>
      <UniformGrid DockPanel.Dock="Top" Columns="2" Margin="0,0,0,8">
        <Button x:Name="AddPhotos" Content="Add photos" Margin="0,0,4,0"/><Button x:Name="AddFolder" Content="Add folder" Margin="4,0,0,0"/></UniformGrid>
      <UniformGrid DockPanel.Dock="Bottom" Columns="3" Margin="0,8,0,0">
        <Button x:Name="SelectAll" Content="Select all" Padding="4,6" Margin="0,0,4,0"/><Button x:Name="SelectNone" Content="Select none" Padding="4,6" Margin="2,0"/>
        <Button x:Name="RemovePhotos" Content="Take off list" Padding="4,6" Margin="4,0,0,0" ToolTip="Takes the selected photos off this list. The files are not deleted."/></UniformGrid>
      <TextBlock x:Name="CountText" DockPanel.Dock="Top" Foreground="#BDBDBD" Margin="4,0,0,4"/>
      <ListBox x:Name="PhotoList" AutomationProperties.Name="Photos" SelectionMode="Multiple" Background="#252525" BorderThickness="0" ItemContainerStyle="{StaticResource PhotoTile}" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
        <ListBox.ItemsPanel><ItemsPanelTemplate><WrapPanel/></ItemsPanelTemplate></ListBox.ItemsPanel></ListBox>
    </DockPanel>

    <DockPanel Grid.Column="1" Margin="14,0">
      <DockPanel DockPanel.Dock="Top" Margin="0,4,0,8">
        <TextBlock x:Name="ShownState" DockPanel.Dock="Right" Foreground="#F0A830"/><TextBlock x:Name="ShownName" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/></DockPanel>
      <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,8,0,0">
        <Button x:Name="Previous" Content="Previous"/><Button x:Name="Compare" Content="Show original" MinWidth="120" Margin="8,0"/><Button x:Name="Next" Content="Next"/></StackPanel>
      <Border Background="#141414"><Grid>
        <TextBlock x:Name="Empty" Text="Add photos to start, or drop them here" Foreground="#BDBDBD" FontSize="16" HorizontalAlignment="Center" VerticalAlignment="Center"/>
        <Image x:Name="Preview" AutomationProperties.Name="Preview" Stretch="Uniform" StretchDirection="DownOnly" Margin="8"/>
        <Border x:Name="Wait" Visibility="Collapsed" Background="#E6202020" CornerRadius="6" Padding="24,16" HorizontalAlignment="Center" VerticalAlignment="Center">
          <StackPanel><TextBlock x:Name="WaitText" AutomationProperties.LiveSetting="Polite" FontSize="16" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,0,0,10"/>
            <ProgressBar x:Name="WaitBar" Width="240" Height="6" Background="#3A3A3A" Foreground="#F0A830" BorderThickness="0"/></StackPanel></Border></Grid></Border>
    </DockPanel>

    <DockPanel Grid.Column="2">
      <StackPanel DockPanel.Dock="Bottom">
        <DockPanel Margin="0,10,0,0"><TextBlock x:Name="StrengthText" DockPanel.Dock="Right" Text="100%"/><TextBlock Text="Strength"/></DockPanel>
        <Slider x:Name="Strength" AutomationProperties.Name="Strength" Minimum="1" Maximum="100" Value="100" TickFrequency="1" IsSnapToTickEnabled="True" LargeChange="10" Margin="0,4,0,10"/>
        <Button x:Name="PreviewSwitch" Content="Preview: on" Margin="0,0,0,8" ToolTip="Shows the chosen theme on the current photo, without applying it"/>
        <Button x:Name="Apply" Content="Apply" Background="#F0A830" Foreground="#1E1E1E" FontWeight="SemiBold" Padding="12,10"/>
        <Border Height="1" Background="#3A3A3A" Margin="0,16"/>
        <TextBlock Text="Export to"/>
        <TextBlock x:Name="OutText" Foreground="#BDBDBD" TextWrapping="Wrap" Margin="0,2,0,8" MaxHeight="54" TextTrimming="CharacterEllipsis"/>
        <UniformGrid Columns="2" Margin="0,0,0,10"><Button x:Name="ChooseOut" Content="Choose folder" Padding="4,6" Margin="0,0,4,0"/><Button x:Name="DefaultOut" Content="Use default" Padding="4,6" Margin="4,0,0,0"/></UniformGrid>
        <Button x:Name="Export" Content="Export" Background="#2F7D5B" FontWeight="SemiBold" Padding="12,10"/>
      </StackPanel>
      <TextBlock DockPanel.Dock="Top" Text="Theme" Margin="0,4,0,6" FontWeight="SemiBold"/>
      <ListBox x:Name="ThemeList" AutomationProperties.Name="Themes" Background="#252525" BorderThickness="0" ItemContainerStyle="{StaticResource ThemeRow}" DisplayMemberPath="Name"/>
    </DockPanel>

    <TextBlock Grid.Row="2" Grid.ColumnSpan="3" Margin="0,8,0,0" HorizontalAlignment="Center" FontSize="12" Foreground="#B0B0B0">Made with care by <Hyperlink x:Name="GitHub" NavigateUri="https://github.com/Aizaz-hash" Foreground="#F0A830" ToolTip="https://github.com/Aizaz-hash">Aizaz-hash</Hyperlink>. Free and open source.</TextBlock>
    <DockPanel Grid.Row="1" Grid.ColumnSpan="3" Margin="0,12,0,0" MinHeight="30">
      <Button x:Name="OpenOut" DockPanel.Dock="Right" Content="Open exported folder" Padding="10,4" Visibility="Collapsed"/>
      <ProgressBar x:Name="Progress" DockPanel.Dock="Right" Width="220" Height="8" Margin="12,0" Background="#3A3A3A" Foreground="#F0A830" BorderThickness="0" Visibility="Collapsed"/>
      <TextBlock x:Name="Status" AutomationProperties.LiveSetting="Polite" VerticalAlignment="Center" TextWrapping="Wrap"/>
    </DockPanel>
  </Grid>
</Window>
'@
$window=[Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
$ui=@{}; $xaml.SelectNodes('//*[@*[local-name()="Name" and namespace-uri()="http://schemas.microsoft.com/winfx/2006/xaml"]]') | ForEach-Object {
  $n=$_.GetAttribute('Name','http://schemas.microsoft.com/winfx/2006/xaml'); $c=$window.FindName($n); if($c){ $ui[$n]=$c } }

$cli='C:\Program Files\ArtCraft\PhotoCraft\photocraft-cli.exe'
# Photo types: ordinary, other pictures, and camera RAW
$kinds='jpg jpeg jpe jfif png tif tiff','bmp dib gif webp heic heif hif avif jxl jxr wdp jp2 j2c tga dds dpx exr hdr ppm pgm pbm pcx qoi psd psb pcraft','3fr arw cr2 cr3 crw dcr dng erf fff iiq kdc mef mos mrw nef nrw orf pef raf rw2 rwl sr2 srf srw x3f'
$types='^\.('+(($kinds -join ' ') -replace ' ','|')+')$'; $ordinary='^\.('+($kinds[0] -replace ' ','|')+')$'
# The edited copy keeps the photo's name. If DSC_1.JPG and DSC_1.NEF are together, the second becomes DSC_1_NEF.jpg
function Get-OutName($path){
  $f=Get-Item -LiteralPath $path
  $same=@(Get-ChildItem -LiteralPath $f.DirectoryName -File | Where-Object { $_.BaseName -eq $f.BaseName -and $_.Extension -match $types } | Sort-Object @{Expression={$_.Extension -notmatch '^\.jpe?g$'}},Extension)
  if($same.Count -lt 2 -or $same[0].Name -eq $f.Name){ $f.BaseName } else { $f.BaseName+'_'+$f.Extension.TrimStart('.').ToUpper() } }
$openCode=@'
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
'@
$items=New-Object 'System.Collections.ObjectModel.ObservableCollection[PhotoItem]'; $ui.PhotoList.ItemsSource=$items
$themes=@(Get-ChildItem -LiteralPath $PSScriptRoot -Directory -Filter '* Theme' | ForEach-Object {
  $s=@(Get-ChildItem -LiteralPath $_.FullName -File -Filter 'Apply-*.ps1')[0]
  if($s){ [pscustomobject]@{ Name=$_.Name -replace ' Theme$',''; Script=$s.FullName } } })
if(-not $themes.Count){ throw 'No theme folders were found next to Photo-Editor.ps1.' }
$ui.ThemeList.ItemsSource=$themes

$work=Join-Path ([IO.Path]::GetTempPath()) ('PhotoThemes\editor-'+[guid]::NewGuid().ToString('N')); [void](New-Item -ItemType Directory -Force $work)
$pool=[RunspaceFactory]::CreateRunspacePool(1,4); $pool.Open()
$tasks=New-Object Collections.ArrayList
$script:current=$null; $script:showOriginal=$false; $script:bulk=$false; $script:serial=0
$script:previewOn=$true; $script:trials=@{}; $script:trialDue=$null; $script:shownItem=$null
$script:busy=''; $script:batch=$null; $script:lastOut=$null
$script:outDir=if($Out){ [IO.Path]::GetFullPath($Out) }else{ $null }

# ---- Background work ----
# A small upright copy, used for the thumbnail and for trying themes quickly
$loadCode={ param($path,$dest,$cli,$ordinary,$openCode)
  Add-Type -AssemblyName System.Drawing
  $special=$null; if([IO.Path]::GetExtension($path) -notmatch $ordinary){ . ([scriptblock]::Create($openCode)); $special=Open-Special $path; $path=$special.Look }
  $i=[Drawing.Image]::FromFile($path)
  try{
    if($i.PropertyIdList -contains 274){ $turn=@{2='RotateNoneFlipX';3='Rotate180FlipNone';4='Rotate180FlipX';5='Rotate90FlipX';6='Rotate90FlipNone';7='Rotate270FlipX';8='Rotate270FlipNone'}[[int]$i.GetPropertyItem(274).Value[0]]; if($turn){ $i.RotateFlip($turn) } }
    $k=[Math]::Min(1.0,1400/[Math]::Max($i.Width,$i.Height)); $b=New-Object Drawing.Bitmap $i,([int][Math]::Max(1,$i.Width*$k)),([int][Math]::Max(1,$i.Height*$k))
    $jpg=[Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'
    $q=New-Object Drawing.Imaging.EncoderParameters 1; $q.Param[0]=New-Object Drawing.Imaging.EncoderParameter ([Drawing.Imaging.Encoder]::Quality),95L
    $b.Save($dest,$jpg,$q); $b.Dispose()
  } finally { $i.Dispose(); if($special){ Remove-Item $special.Edit,$special.Look -ErrorAction SilentlyContinue } } }
# Apply: the theme script's own single-photo mode, on the small copy
$applyCode={ param($script,$small,$out,$strength)
  [void](New-Item -ItemType Directory -Force $out); & $script -In $out -One $small -Out $out -Strength $strength }
# Export: the theme script exactly as run from the command line, on the original photos
$exportCode={ param($jobs)
  for($n=0;$n -lt $jobs.Count;$n++){ $j=$jobs[$n]; $go=$j.Go
    try{ & $j.Script @go | ForEach-Object { [pscustomobject]@{Job=$n;Line="$_"} } } catch { [pscustomobject]@{Job=$n;Line="ERROR $($_.Exception.Message)"} } } }

function Start-Work($kind,$item,$code,$values){
  $ps=[PowerShell]::Create(); $ps.RunspacePool=$pool; [void]$ps.AddScript($code.ToString()); foreach($v in $values){ [void]$ps.AddArgument($v) }
  $in=New-Object 'System.Management.Automation.PSDataCollection[psobject]'; $in.Complete()
  $output=New-Object 'System.Management.Automation.PSDataCollection[psobject]'
  $t=@{Kind=$kind;Item=$item;Shell=$ps;Output=$output;Values=$values}; $t.Handle=$ps.BeginInvoke($in,$output); [void]$tasks.Add($t) }

# Preview: the chosen theme on the current photo, kept apart from what has been applied
function Get-Trial {
  $c=$script:current; $h=$ui.ThemeList.SelectedItem
  if($script:previewOn -and $c -and $c.State -eq 'ready' -and $h){ $n=[int]$ui.Strength.Value; @{Key="$($c.Path)|$($h.Script)|$n";Item=$c;Theme=$h;Strength=$n;Text="$($h.Name)$(if($n -lt 100){" $n%"})"} } }
function Request-Preview($wait=0){ $script:trialDue=[DateTime]::Now.AddMilliseconds($wait) }
function Start-Preview {
  $script:trialDue=$null; $w=Get-Trial
  # Only the newest choice matters: stop any preview that is no longer wanted
  $running=$false
  foreach($x in @($tasks | Where-Object { $_.Kind -eq 'preview' -and -not $_.Stopped })){
    if($w -and $x.Values[4] -eq $w.Key){ $running=$true } else { $x.Stopped=$true; [void]$x.Shell.BeginStop($null,$null) } }
  if($w -and -not $script:trials.ContainsKey($w.Key) -and -not $running){
    $script:serial++
    Start-Work 'preview' $w.Item $applyCode @($w.Theme.Script,$w.Item.Small,(Join-Path $work "p$($script:serial)"),$w.Strength,$w.Key) }
  Show-Current }

# ---- Screen ----
function Set-Status($text,$kind='info'){ $ui.Status.Text=$text; $ui.Status.Foreground=@{info='#EDEDED';good='#7FD6A8';bad='#FF9B8A'}[$kind] }
function Open-Picture($path,$width){
  $b=New-Object Windows.Media.Imaging.BitmapImage; $b.BeginInit(); $b.CacheOption='OnLoad'; $b.UriSource=New-Object Uri $path
  if($width){ $b.DecodePixelWidth=$width }; $b.EndInit(); $b.Freeze(); $b }
function Get-Selected { @($items | Where-Object { $ui.PhotoList.SelectedItems.Contains($_) }) }
function Get-Noun($n){ if($n -eq 1){'1 photo'}else{"$n photos"} }
function Get-Look($i){ if($i.Strength -lt 100){"$($i.Theme) $($i.Strength)%"}else{$i.Theme} }

function Update-Screen {
  $sel=@(Get-Selected); $ready=@($sel | Where-Object State -eq 'ready'); $edited=@($ready | Where-Object Result); $free=-not $script:busy
  $ui.CountText.Text=if($items.Count){ "$(Get-Noun $items.Count), $($sel.Count) selected" }else{'No photos yet'}
  $ui.Apply.Content=if($ready.Count){"Apply to $(Get-Noun $ready.Count)"}else{'Apply'}; $ui.Apply.IsEnabled=$free -and $ready.Count -gt 0 -and [bool]$ui.ThemeList.SelectedItem
  $ui.Export.Content=if($edited.Count){"Export $(Get-Noun $edited.Count)"}else{'Export'}; $ui.Export.IsEnabled=$free -and $edited.Count -gt 0
  $ui.RemovePhotos.IsEnabled=$free -and $sel.Count -gt 0; $ui.SelectAll.IsEnabled=$items.Count -gt 0; $ui.SelectNone.IsEnabled=$sel.Count -gt 0
  $ui.ChooseOut.IsEnabled=$free; $ui.DefaultOut.IsEnabled=$free -and [bool]$script:outDir
  $ui.OutText.Text=if($script:outDir){$script:outDir}else{'A folder named after the theme, next to your photos'}; $ui.OutText.ToolTip=$ui.OutText.Text
  $ui.Previous.IsEnabled=$ui.Next.IsEnabled=$items.Count -gt 1 }

function Show-Wait($text){ $ui.WaitText.Text=$text; $ui.WaitBar.IsIndeterminate=[bool]$text; $ui.Wait.Visibility=if($text){'Visible'}else{'Collapsed'} }

function Show-Current {
  $c=$script:current
  $ui.Empty.Visibility=if($items.Count){'Collapsed'}else{'Visible'}; $w=Get-Trial; $ui.Compare.IsEnabled=[bool]($c -and ($c.Result -or $w)); $ui.PreviewSwitch.Content="Preview: $(if($script:previewOn){'on'}else{'off'})"
  $ui.Compare.Content=if($script:showOriginal){'Show edited'}else{'Show original'}
  Show-Wait ''; if($script:shownItem -ne $c){ $ui.Preview.Source=$null }; $ui.ShownName.Text=''; $ui.ShownState.Text=''
  if(-not $c){ return }
  $ui.ShownName.Text=$c.Name
  if($c.State -eq 'loading'){ $ui.ShownState.Text='Loading...'; Show-Wait 'Opening photo...'; return }
  if($c.State -eq 'error'){ $ui.ShownState.Text='This photo could not be opened'; return }
  $file=$c.Small; $text='Original'; $waiting=''
  if(-not $script:showOriginal){
    if($c.Result){ $file=$c.Result; $text="$(Get-Look $c) (applied)" }
    if($w -and -not ($c.Result -and $c.Script -eq $w.Theme.Script -and $c.Strength -eq $w.Strength)){
      $made=$script:trials[$w.Key]
      if($made){ $file=$made; $text="$($w.Text) (preview, not applied)" } elseif($script:trials.ContainsKey($w.Key)){ $text="$($w.Text) could not be previewed" } else { $text="Previewing $($w.Text)..."; $waiting=$text } } }
  if($c.Badge -eq 'Applying...'){ $waiting="Applying $($script:batch.Theme)..." }
  $ui.ShownState.Text=$text; Show-Wait $waiting
  # While waiting, the last picture of this photo stays on screen
  if(-not ($waiting -and $script:shownItem -eq $c)){ $ui.Preview.Source=Open-Picture $file; $script:shownItem=$c } }

function Set-Current($i){
  if($script:current){ $script:current.IsCurrent=$false }
  $script:current=$i; $script:showOriginal=$false
  if($i){ $i.IsCurrent=$true; $ui.PhotoList.ScrollIntoView($i) }
  Start-Preview }

function Step-Current($by){
  if(-not $items.Count){ return }
  $at=if($script:current){ $items.IndexOf($script:current)+$by }else{0}
  Set-Current $items[(($at % $items.Count)+$items.Count)%$items.Count] }

function Set-Busy($name,$total){
  $script:busy=$name
  $ui.Progress.Visibility=if($name){'Visible'}else{'Collapsed'}
  if($name){ $ui.Progress.Maximum=[Math]::Max(1,$total); $ui.Progress.Value=0; $ui.OpenOut.Visibility='Collapsed' }
  Update-Screen }

# ---- Actions ----
function Add-Photos($paths){
  $files=@(foreach($p in $paths){ $f=Get-Item -LiteralPath $p -ErrorAction SilentlyContinue
    if($f -and $f.PSIsContainer){ Get-ChildItem -LiteralPath $f.FullName -File | Where-Object Extension -match $types } elseif($f -and $f.Extension -match $types){ $f } })
  $have=@{}; foreach($i in $items){ $have[$i.Path]=1 }; $new=0
  foreach($f in $files){
    if($have[$f.FullName]){ continue }; $have[$f.FullName]=1; $new++
    $i=New-Object PhotoItem; $i.Path=$f.FullName; $i.Folder=$f.DirectoryName; $i.Name=$f.Name; $i.BaseName=$f.BaseName; $i.State='loading'; $i.Badge='Loading...'; $i.Strength=100
    $script:serial++; $i.Small=Join-Path $work "$($script:serial).jpg"; $items.Add($i); Start-Work 'load' $i $loadCode @($i.Path,$i.Small,$cli,$ordinary,$openCode) }
  if($new){ Set-Status "Added $(Get-Noun $new). Click photos to select them." }
  elseif($files.Count){ Set-Status 'Those photos are already in the list.' }
  else { Set-Status 'No photos found there.' 'bad' }
  if(-not $script:current -and $items.Count){ Set-Current $items[0] }
  Update-Screen }

function Invoke-Apply {
  $theme=$ui.ThemeList.SelectedItem; $targets=@(Get-Selected | Where-Object State -eq 'ready')
  if($script:busy -or -not $theme -or -not $targets.Count){ return }
  $strength=[int]$ui.Strength.Value; $script:batch=@{Total=$targets.Count;Done=0;Failed=@();Theme=$theme.Name}
  Set-Busy 'apply' $targets.Count; Set-Status "Applying $($theme.Name) to $(Get-Noun $targets.Count)..."
  foreach($i in $targets){ $script:serial++; $i.Badge='Applying...'; Start-Work 'apply' $i $applyCode @($theme.Script,$i.Small,(Join-Path $work "r$($script:serial)"),$strength,$theme.Name) }
  Show-Current }

function Invoke-Export {
  $targets=@(Get-Selected | Where-Object { $_.State -eq 'ready' -and $_.Result }); if($script:busy -or -not $targets.Count){ return }
  $noTheme=@(Get-Selected | Where-Object { $_.State -eq 'ready' -and -not $_.Result }).Count
  if($script:outDir){
    $o=$script:outDir.TrimEnd('\')
    if(@($targets | Where-Object { $_.Folder.TrimEnd('\') -eq $o }).Count){ Set-Status 'That export folder holds the original photos. Choose a different folder, so your originals stay safe.' 'bad'; return } }
  # Exported photos keep their name and become JPG, so two photos must not end up with the same file name
  $clash=@($targets | Group-Object { $(if($script:outDir){''}else{"$($_.Folder)|$($_.Theme)|$($_.Strength)|"})+(Get-OutName $_.Path) } | Where-Object Count -gt 1 | ForEach-Object { $_.Group[0].BaseName })
  $clash=@($clash | Select-Object -Unique)
  if($clash.Count){ Set-Status "Nothing was exported: more than one photo is named $($clash -join ', '). Export them separately, or rename one." 'bad'; return }
  $jobs=@($targets | Group-Object { "$($_.Folder)|$($_.Script)|$($_.Strength)" } | ForEach-Object {
    $f=$_.Group[0]; $go=@{ In=$f.Folder; Only=@($_.Group | ForEach-Object Name); Strength=$f.Strength }; if($script:outDir){ $go.Out=$script:outDir }
    @{ Script=$f.Script; Go=$go; Items=@($_.Group); Saved=$null } })
  $script:batch=@{Total=$targets.Count;Done=0;Read=0;Jobs=$jobs;Start=[DateTime]::Now.AddSeconds(-2);Errors=@();NoTheme=$noTheme}
  Set-Busy 'export' $targets.Count; Set-Status "Exporting $(Get-Noun $targets.Count) at full size..."
  foreach($i in $targets){ $i.Badge='Exporting...' }
  Start-Work 'export' $null $exportCode @(,$jobs) }

function Read-Export($t){
  $b=$script:batch
  while($b.Read -lt $t.Output.Count){
    $o=$t.Output[$b.Read]; $b.Read++
    if($o.Line -match 'Saving to: (.+)$'){ $b.Jobs[$o.Job].Saved=$Matches[1].Trim() }
    elseif($o.Line -match '^\[\d+/\d+\]'){ $b.Done++; $ui.Progress.Value=$b.Done; Set-Status "Exported $($b.Done) of $($b.Total)..."; if($o.Line -match 'FAILED'){ $b.Errors+=$o.Line } }
    elseif($o.Line -match '^ERROR (.+)'){ $b.Errors+=$Matches[1] } } }

function Complete-Export {
  $b=$script:batch; $made=0; $skipped=0; $failed=@(); $places=@()
  foreach($j in $b.Jobs){ foreach($i in $j.Items){
    $file=if($j.Saved){ Join-Path $j.Saved ((Get-OutName $i.Path)+'.jpg') }; $f=if($file){ Get-Item -LiteralPath $file -ErrorAction SilentlyContinue }
    if(-not $f){ $failed+=$i.Name; $i.Badge="Export failed: $(Get-Look $i)" }
    elseif($f.LastWriteTime -lt $b.Start){ $skipped++; $places+=$j.Saved; $i.Badge="Already there: $(Get-Look $i)" }
    else { $made++; $places+=$j.Saved; $i.Badge="Exported: $(Get-Look $i)" } } }
  $places=@($places | Select-Object -Unique); $script:lastOut=if($places.Count){$places[0]}else{$null}
  $say=@(); if($made){ $say+="Exported $(Get-Noun $made) to $(if($places.Count -eq 1){$places[0]}else{"$($places.Count) folders"})." }
  if($skipped){ $say+="$(Get-Noun $skipped) not exported, because a file with that name is already in the folder. Nothing was overwritten." }
  if($failed.Count){ $say+="Could not export $($failed -join ', '). $($b.Errors | Select-Object -First 1)" }
  if($b.NoTheme){ $say+="$(Get-Noun $b.NoTheme) left out, because no theme was applied." }
  Set-Busy '' 0; $ui.OpenOut.Visibility=if($script:lastOut){'Visible'}else{'Collapsed'}
  Set-Status ($say -join ' ') $(if($failed.Count){'bad'}elseif($made){'good'}else{'info'}) }

function Complete-Task($t){
  $i=$t.Item; $problem=''
  try{ [void]$t.Shell.EndInvoke($t.Handle) }catch{ $problem=$_.Exception.Message }
  if(-not $problem -and $t.Shell.Streams.Error.Count){ $problem="$($t.Shell.Streams.Error[0])" }
  if($t.Kind -eq 'load'){
    if(Test-Path -LiteralPath $i.Small){ $i.State='ready'; $i.Badge='Original'; $i.Thumb=Open-Picture $i.Small 160 } else { $i.State='error'; $i.Badge='Cannot open'; Set-Status "$($i.Name) could not be opened. $(if($problem){$problem}else{'The file may be damaged.'})" 'bad' }
    if($i -eq $script:current){ Start-Preview } }
  elseif($t.Kind -eq 'preview'){
    $file=Join-Path $t.Values[2] ([IO.Path]::GetFileName($i.Small)); 
    if(-not $t.Stopped){ $script:trials[$t.Values[4]]=if(Test-Path -LiteralPath $file){$file}else{''}; Start-Preview } }
  elseif($t.Kind -eq 'apply'){
    $file=Join-Path $t.Values[2] ([IO.Path]::GetFileName($i.Small)); $b=$script:batch; $b.Done++; $ui.Progress.Value=$b.Done
    if(Test-Path -LiteralPath $file){ $i.Result=$file; $i.Script=$t.Values[0]; $i.Strength=$t.Values[3]; $i.Theme=$t.Values[4]; $i.Badge=Get-Look $i; $i.Thumb=Open-Picture $file 160 }
    else { $b.Failed+=$i.Name; $i.Badge=if($i.Result){Get-Look $i}else{'Original'}; $b.Reason="$($t.Output | Select-Object -Last 1) $problem".Trim() }
    if($i -eq $script:current){ $script:showOriginal=$false; Show-Current }
    if($b.Done -ge $b.Total){ $ok=$b.Total-$b.Failed.Count; Set-Busy '' 0
      if($b.Failed.Count){ Set-Status "$($b.Theme) could not be applied to $($b.Failed -join ', '). $($b.Reason)" 'bad' } else { Set-Status "$($b.Theme) applied to $(Get-Noun $ok). Nothing is saved until you export." 'good' } }
    else { Set-Status "Applying $($b.Theme): $($b.Done) of $($b.Total) done..." } }
  else { Read-Export $t; if($problem){ $script:batch.Errors+=$problem }; Complete-Export }
  $t.Shell.Dispose(); Update-Screen }

$timer=New-Object Windows.Threading.DispatcherTimer; $timer.Interval=[TimeSpan]::FromMilliseconds(120)
$timer.Add_Tick({
  if($script:trialDue -and [DateTime]::Now -ge $script:trialDue){ Start-Preview }
  foreach($t in @($tasks)){ if($t.Kind -eq 'export'){ Read-Export $t }; if($t.Handle.IsCompleted){ $tasks.Remove($t); Complete-Task $t } } })

# ---- Buttons ----
$ui.PhotoList.Add_SelectionChanged({ param($s,$e)
  if($script:bulk){ return }
  if($e.AddedItems.Count -eq 1){ Set-Current $e.AddedItems[0] } elseif($e.RemovedItems.Count -eq 1 -and $items.Contains($e.RemovedItems[0])){ Set-Current $e.RemovedItems[0] }
  Update-Screen })
$ui.AddPhotos.Add_Click({ $d=New-Object Microsoft.Win32.OpenFileDialog; $d.Multiselect=$true; $d.Title='Add photos'; $d.Filter='Photos and RAW files|'+((($kinds -join ' ') -split ' ' | ForEach-Object { "*.$_" }) -join ';'); if($d.ShowDialog($window)){ Add-Photos $d.FileNames } })
$ui.AddFolder.Add_Click({ $d=New-Object Windows.Forms.FolderBrowserDialog; $d.Description='Add every photo in a folder'; $d.ShowNewFolderButton=$false; if($d.ShowDialog() -eq 'OK'){ Add-Photos @($d.SelectedPath) } })
$ui.SelectAll.Add_Click({ $script:bulk=$true; $ui.PhotoList.SelectAll(); $script:bulk=$false; Update-Screen })
$ui.SelectNone.Add_Click({ $script:bulk=$true; $ui.PhotoList.UnselectAll(); $script:bulk=$false; Update-Screen })
$ui.RemovePhotos.Add_Click({
  $gone=@(Get-Selected); $script:bulk=$true; foreach($i in $gone){ [void]$items.Remove($i) }; $script:bulk=$false
  if($gone -contains $script:current){ Set-Current $(if($items.Count){$items[0]}else{$null}) }
  Set-Status "Took $(Get-Noun $gone.Count) off the list. The files were not deleted."; Update-Screen })
$ui.Previous.Add_Click({ Step-Current -1 }); $ui.Next.Add_Click({ Step-Current 1 })
$ui.Compare.Add_Click({ $script:showOriginal=-not $script:showOriginal; Show-Current })
$ui.Strength.Add_ValueChanged({ $ui.StrengthText.Text="$([int]$ui.Strength.Value)%"; $script:showOriginal=$false; Request-Preview 300 })
$ui.ThemeList.Add_SelectionChanged({ $script:showOriginal=$false; Start-Preview; Update-Screen })
$ui.PreviewSwitch.Add_Click({ $script:previewOn=-not $script:previewOn; $script:showOriginal=$false; Start-Preview })
$ui.Apply.Add_Click({ Invoke-Apply }); $ui.Export.Add_Click({ Invoke-Export })
$ui.ChooseOut.Add_Click({ $d=New-Object Windows.Forms.FolderBrowserDialog; $d.Description='Choose where exported photos are saved'; if($script:outDir -and (Test-Path -LiteralPath $script:outDir)){ $d.SelectedPath=$script:outDir }; if($d.ShowDialog() -eq 'OK'){ $script:outDir=$d.SelectedPath; Update-Screen } })
$ui.DefaultOut.Add_Click({ $script:outDir=$null; Update-Screen })
$ui.GitHub.Add_RequestNavigate({ param($from,$e) Start-Process $e.Uri.AbsoluteUri; $e.Handled=$true })
$ui.OpenOut.Add_Click({ if($script:lastOut){ Start-Process explorer.exe "`"$($script:lastOut)`"" } })
$window.Add_DragOver({ param($s,$e) $e.Effects=if($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)){'Copy'}else{'None'}; $e.Handled=$true })
$window.Add_Drop({ param($s,$e) if($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)){ Add-Photos $e.Data.GetData([Windows.DataFormats]::FileDrop) } })
$window.Add_Closing({ param($s,$e)
  if($script:busy -eq 'export' -and [Windows.MessageBox]::Show($window,'Photos are still being exported. Close anyway?','Photo editor','YesNo','Warning') -ne 'Yes'){ $e.Cancel=$true } })

Show-Current; Update-Screen; Set-Status 'Add photos, click the ones you want, choose a theme to preview it, then Apply and Export.'
if($Photos){ Add-Photos $Photos }
$timer.Start(); [void]$window.ShowDialog(); $timer.Stop()
foreach($t in @($tasks)){ try{ $t.Shell.Stop() }catch{} }
$pool.Close(); Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
