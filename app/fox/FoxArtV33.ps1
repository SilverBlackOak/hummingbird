# Walk-only override. Every other state retains the v30 bitmap objects.
$script:foxV33Base=${function:Get-FoxFramesArtV32}
$script:foxV33Frames=@{};$script:foxV33Models=@{};$script:foxV33Live=@{}
Add-Type -Path (Join-Path $script:root 'fox/FoxWalkV33.cs')
function Get-FoxFramesArtV33([string]$color){
 if(-not $script:foxV33Frames.ContainsKey($color)){
  $base=& $script:foxV33Base $color;$original=& $script:foxV30Base $color
  $model=[FoxWalkV33+Model]::new((Get-FoxCycleBytes $original.idle[0]),(Get-FoxCycleBytes $original.walk[1]))
  $script:foxV33Models[$color]=$model
  $result=@{};foreach($key in $base.Keys){$result[$key]=$base[$key]}
  $result.walk=@(foreach($i in 0..7){New-FoxV30Bitmap ([FoxWalkV33]::Walk($model,($i/8.0)))})
  foreach($frame in $result.walk){$script:foxV30Corrected.Add($frame)|Out-Null;$script:foxFrameColors[$frame.GetHashCode()]=$color}
  $script:foxV33Frames[$color]=$result
 };return $script:foxV33Frames[$color]
}
function Get-FoxWalkFrameV33([double]$phase){
 $bytes=[FoxWalkV33]::Walk($script:foxV33Models[$script:companionSettings.Palette],$phase)
 $key=$script:companionSettings.Palette+'-'+[FoxWalkV33]::PixelKey($bytes)
 if(-not $script:foxV33Live.ContainsKey($key)){
  if($script:foxV33Live.Count -gt 256){foreach($old in $script:foxV33Live.Values){$script:foxV30Corrected.Remove($old)|Out-Null};$script:foxV33Live.Clear();$script:foxStyled.Clear()}
  $frame=New-FoxV30Bitmap $bytes;$script:foxFrameColors[$frame.GetHashCode()]=$script:companionSettings.Palette
  $script:foxV33Live[$key]=$frame;$script:foxV30Corrected.Add($frame)|Out-Null
 };return $script:foxV33Live[$key]
}




