# Walk-only override. Every other state retains the v30 bitmap objects.
$script:foxV34Base=${function:Get-FoxFramesArtV33}
$script:foxV34Frames=@{};$script:foxV34Models=@{};$script:foxV34Live=@{}
Add-Type -Path (Join-Path $script:root 'fox/FoxWalkV34.cs')
function Get-FoxFramesArtV34([string]$color){
 if(-not $script:foxV34Frames.ContainsKey($color)){
  $base=& $script:foxV34Base $color;$original=& $script:foxV30Base $color
  $model=[FoxWalkV34+Model]::new((Get-FoxCycleBytes $original.idle[0]),(Get-FoxCycleBytes $original.walk[1]))
  $script:foxV34Models[$color]=$model
  $result=@{};foreach($key in $base.Keys){if($key -ne 'tail'){$result[$key]=$base[$key]}}
  $result.walk=@(foreach($i in 0..15){New-FoxV30Bitmap ([FoxWalkV34]::Walk($model,($i/16.0)))})
  # P1: the approved run is the literal airborne anatomy/palette source.
  # Retain the neutral endpoints. Do not reuse the older jump drawings.
  $result.jump=@($base.idle[0],$base.run[2],$base.run[3],$base.run[4],$base.run[6],$base.run[8],$base.idle[0])
  foreach($frame in $result.walk){$script:foxV30Corrected.Add($frame)|Out-Null;$script:foxFrameColors[$frame.GetHashCode()]=$color}
  $script:foxV34Frames[$color]=$result
 };return $script:foxV34Frames[$color]
}
function Get-FoxWalkFrameV34([double]$phase,[double]$settle=0,[double]$entry=-1){
 $root=if($script:fox -and $script:foxImage){$script:fox.X/($script:foxImage.Width/128)}else{0}
 $heading=if($script:fox){$script:fox.Facing}else{1}
 $bytes=[FoxWalkV34]::WalkAt($script:foxV34Models[$script:companionSettings.Palette],$phase,$settle,$entry,$root,$heading)
 $key=$script:companionSettings.Palette+'-'+[FoxWalkV34]::PixelKey($bytes)
 if(-not $script:foxV34Live.ContainsKey($key)){
  if($script:foxV34Live.Count -gt 256){foreach($old in $script:foxV34Live.Values){$script:foxV30Corrected.Remove($old)|Out-Null};$script:foxV34Live.Clear();$script:foxStyled.Clear()}
  $frame=New-FoxV30Bitmap $bytes;$script:foxFrameColors[$frame.GetHashCode()]=$script:companionSettings.Palette
  $script:foxV34Live[$key]=$frame;$script:foxV30Corrected.Add($frame)|Out-Null
 };return $script:foxV34Live[$key]
}






