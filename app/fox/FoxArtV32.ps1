# Walk-only override. Every other state retains the v30 bitmap objects.
$script:foxV32Base=${function:Get-FoxFramesArtV31}
$script:foxV32Frames=@{};$script:foxV32Models=@{};$script:foxV32Live=@{}
Add-Type -Path (Join-Path $script:root 'fox/FoxWalkV32.cs')
function Get-FoxFramesArtV32([string]$color){
 if(-not $script:foxV32Frames.ContainsKey($color)){
  $base=& $script:foxV32Base $color;$original=& $script:foxV30Base $color
  $model=[FoxWalkV32+Model]::new((Get-FoxCycleBytes $original.idle[0]),(Get-FoxCycleBytes $original.walk[1]))
  $script:foxV32Models[$color]=$model
  $result=@{};foreach($key in $base.Keys){$result[$key]=$base[$key]}
  $result.walk=@(foreach($i in 0..7){New-FoxV30Bitmap ([FoxWalkV32]::Walk($model,($i/8.0)))})
  foreach($frame in $result.walk){$script:foxV30Corrected.Add($frame)|Out-Null;$script:foxFrameColors[$frame.GetHashCode()]=$color}
  $script:foxV32Frames[$color]=$result
 };return $script:foxV32Frames[$color]
}
function Get-FoxWalkFrameV32([double]$phase){
 $bytes=[FoxWalkV32]::Walk($script:foxV32Models[$script:companionSettings.Palette],$phase)
 $key=$script:companionSettings.Palette+'-'+[FoxWalkV32]::PixelKey($bytes)
 if(-not $script:foxV32Live.ContainsKey($key)){
  if($script:foxV32Live.Count -gt 256){foreach($old in $script:foxV32Live.Values){$script:foxV30Corrected.Remove($old)|Out-Null};$script:foxV32Live.Clear();$script:foxStyled.Clear()}
  $frame=New-FoxV30Bitmap $bytes;$script:foxFrameColors[$frame.GetHashCode()]=$script:companionSettings.Palette
  $script:foxV32Live[$key]=$frame;$script:foxV30Corrected.Add($frame)|Out-Null
 };return $script:foxV32Live[$key]
}


