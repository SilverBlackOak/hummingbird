# Walk-only override. Every other state retains the v30 bitmap objects.
$script:foxV31Base=${function:Get-FoxFramesArtV30}
$script:foxV31Frames=@{};$script:foxV31Models=@{};$script:foxV31Live=@{}
Add-Type -Path (Join-Path $script:root 'fox/FoxWalkV31.cs')
function Get-FoxFramesArtV31([string]$color){
 if(-not $script:foxV31Frames.ContainsKey($color)){
  $base=& $script:foxV31Base $color;$original=& $script:foxV30Base $color
  $model=[FoxWalkV31+Model]::new((Get-FoxCycleBytes $original.idle[0]),(Get-FoxCycleBytes $original.walk[1]))
  $script:foxV31Models[$color]=$model
  $result=@{};foreach($key in $base.Keys){$result[$key]=$base[$key]}
  $result.walk=@(foreach($i in 0..7){New-FoxV30Bitmap ([FoxWalkV31]::Walk($model,($i/8.0)))})
  foreach($frame in $result.walk){$script:foxV30Corrected.Add($frame)|Out-Null;$script:foxFrameColors[$frame.GetHashCode()]=$color}
  $script:foxV31Frames[$color]=$result
 };return $script:foxV31Frames[$color]
}
function Get-FoxWalkFrameV31([double]$phase){
 $bytes=[FoxWalkV31]::Walk($script:foxV31Models[$script:companionSettings.Palette],$phase)
 $key=$script:companionSettings.Palette+'-'+[FoxWalkV31]::PixelKey($bytes)
 if(-not $script:foxV31Live.ContainsKey($key)){
  if($script:foxV31Live.Count -gt 256){foreach($old in $script:foxV31Live.Values){$script:foxV30Corrected.Remove($old)|Out-Null};$script:foxV31Live.Clear();$script:foxStyled.Clear()}
  $frame=New-FoxV30Bitmap $bytes;$script:foxFrameColors[$frame.GetHashCode()]=$script:companionSettings.Palette
  $script:foxV31Live[$key]=$frame;$script:foxV30Corrected.Add($frame)|Out-Null
 };return $script:foxV31Live[$key]
}
