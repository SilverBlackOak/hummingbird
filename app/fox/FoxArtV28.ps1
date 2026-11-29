# Ten-frame mechanically ordered lope. The user-approved walk, idle, sleep,
# menu sprite, and all bird frames remain delegated to v27.
$script:foxV28Base=${function:Get-FoxFramesArtV22}
$script:foxV28Frames=@{}
$script:foxV28Atlas=$null
function Get-FoxFramesArtV28([string]$color){
 if(-not $script:foxV28Frames.ContainsKey($color)){
  $base=& $script:foxV28Base $color
  if(-not $script:foxV28Atlas){
   $atlas=Read-FoxAtlas 'fox-run-v28.png' @(0,10000)
   if($atlas.Rows[0].Count -ne 10){throw ('The v28 run sheet must contain ten isolated frames; found '+$atlas.Rows[0].Count+'.')}
   $script:foxV28Atlas=$atlas
  }
  $atlas=$script:foxV28Atlas
  # One shared floor creates a real contact phase. No pose is individually
  # resized or vertically fitted, so head/hip/tail-root anchors stay stable.
  $floor=($atlas.Rows[0] | ForEach-Object { $_[3]+1 } | Measure-Object -Maximum).Maximum
  $run=@(foreach($cell in $atlas.Rows[0]){Convert-FoxCycle $atlas $cell $color $floor})
  $result=@{};foreach($key in $base.Keys){$result[$key]=@($base[$key])}
  $result.run=$run;$result.chase=$run
  foreach($frames in $result.Values){foreach($frame in $frames){$script:foxFrameColors[$frame.GetHashCode()]=$color}}
  $script:foxV28Frames[$color]=$result
 }
 return $script:foxV28Frames[$color]
}
