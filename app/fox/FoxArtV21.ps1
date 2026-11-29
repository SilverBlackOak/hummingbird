# Static is an actual animation frame, never separately generated artwork.
$script:foxV21Base=${function:Get-FoxFramesArtV18}
$script:foxV21Frames=@{}
function Get-FoxFramesArtV21([string]$color){
 if(-not $script:foxV21Frames.ContainsKey($color)){
  $base=& $script:foxV21Base $color;$result=@{}
  foreach($key in $base.Keys){$result[$key]=@($base[$key])}
  $neutral=$base.run[-1];$result.idle=@($neutral);$result.sit=@($neutral,$neutral,$neutral,$neutral,$neutral)
  $result.sleep[0]=$neutral;$result.wake[-1]=$neutral;$result.jump[0]=$neutral;$result.jump[-1]=$neutral
  $script:foxV21Frames[$color]=$result
 }
 return $script:foxV21Frames[$color]
}
