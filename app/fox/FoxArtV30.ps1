# Correct only walking mechanics and the run's material-colour leak.
$script:foxV30Base=${function:Get-FoxFramesArtV28}
$script:foxV30Frames=@{};$script:foxV30Models=@{};$script:foxV30Live=@{}
$script:foxV30StyleBase=${function:Get-FoxStyleFrameArtV22}
$script:foxV30Corrected=[Collections.Generic.HashSet[object]]::new()
Add-Type -Path (Join-Path $script:root 'fox/FoxCorrectionsV30.cs')
function New-FoxV30Bitmap([byte[]]$pixels){
 $frame=[Windows.Media.Imaging.BitmapSource]::Create(256,180,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$pixels,1024);$frame.Freeze();return $frame
}
function Get-FoxFramesArtV30([string]$color){
 if(-not $script:foxV30Frames.ContainsKey($color)){
  $base=& $script:foxV30Base $color;$silver=& $script:foxV30Base 'Silver'
  $master=Get-FoxCycleBytes $base.idle[0];$silverMaster=Get-FoxCycleBytes $silver.idle[0]
  $model=[FoxCorrectionsV30+Model]::new($master,(Get-FoxCycleBytes $base.walk[1]));$script:foxV30Models[$color]=$model
  $result=@{};foreach($key in $base.Keys){$result[$key]=@($base[$key])}
  $result.walk=@(foreach($i in 0..7){New-FoxV30Bitmap ([FoxCorrectionsV30]::Walk($model,($i/8.0)))})
  # v28 recoloured and requantized each run drawing independently. Always
  # map the canonical Silver frame exactly once, like the approved idle.
  $result.run=@(foreach($i in 0..9){$canonical=Get-FoxCycleBytes $silver.run[$i];New-FoxV30Bitmap ([FoxCorrectionsV30]::CleanRun($canonical,([FoxCoatV22]::Map($canonical,$color)),$silverMaster,$master))})
  $result.chase=$result.run
  foreach($key in @('walk','run')){foreach($frame in $result[$key]){$script:foxV30Corrected.Add($frame) | Out-Null}}
  foreach($frames in $result.Values){foreach($frame in $frames){$script:foxFrameColors[$frame.GetHashCode()]=$color}}
  $script:foxV30Frames[$color]=$result
 };return $script:foxV30Frames[$color]
}
function Get-FoxWalkFrameV30([double]$phase){
 # Quantized feet rather than quantized time. A repeated pose is reused only
 # while its pixels are identical; the distance phase itself stays continuous.
 $bytes=[FoxCorrectionsV30]::Walk($script:foxV30Models[$script:companionSettings.Palette],$phase)
 $key=$script:companionSettings.Palette+'-'+[FoxCorrectionsV30]::PixelKey($bytes)
 if(-not $script:foxV30Live.ContainsKey($key)){
  if($script:foxV30Live.Count -gt 128){
   $script:foxV30Live.Clear();$script:foxStyled.Clear();$script:foxV30Corrected.Clear()
   foreach($set in $script:foxV30Frames.Values){foreach($state in @('walk','run')){foreach($frame in $set[$state]){$script:foxV30Corrected.Add($frame) | Out-Null}}}
  }
  $frame=New-FoxV30Bitmap $bytes;$script:foxFrameColors[$frame.GetHashCode()]=$script:companionSettings.Palette;$script:foxV30Live[$key]=$frame
  $script:foxV30Corrected.Add($frame) | Out-Null
 };return $script:foxV30Live[$key]
}
function Get-FoxStyleFrame($frame,[string]$style){
 if($style -ne 'Retro Pixel' -or -not $script:foxV30Corrected.Contains($frame)){return (& $script:foxV30StyleBase $frame $style)}
 $key=$frame.GetHashCode()
 if(-not $script:foxStyled.ContainsKey($key)){
  $pixels=[FoxCorrectionsV30]::Retro((Get-FoxCycleBytes $frame))
  $small=[Windows.Media.Imaging.BitmapSource]::Create(64,45,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$pixels,256);$small.Freeze();$script:foxStyled[$key]=$small
 };return $script:foxStyled[$key]
}
