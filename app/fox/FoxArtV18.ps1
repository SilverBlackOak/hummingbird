# Complete character frames; no independently rendered limbs or tail.
$script:foxV18Base=$script:foxPreviousFrames
$script:foxV18Frames=@{}
function Get-FoxFramesArtV18([string]$color){
 if(-not $script:foxV18Frames.ContainsKey($color)){
  $base=& $script:foxV18Base $color
  if(-not $script:foxV18Atlas){
   $a=Read-FoxAtlas 'DesktopCompanions_v18-cycles.png' @(0,256,512,768,1024)
   foreach($row in $a.Rows){if($row.Count -ne 6){throw 'Fox v18 atlas must contain six isolated characters per row.'}}
   # Use one scale for every complete frame, including turns; never auto-fit poses.
   $a.Scale=.78;$a.Pixels=[FoxPaletteV15]::Snap($a.Pixels);$script:foxV18Atlas=$a
  }
  $a=$script:foxV18Atlas
  $walk=@(foreach($cell in $a.Rows[0]){Convert-FoxCycle $a $cell $color 254})
  $run=@(foreach($cell in $a.Rows[1]){Convert-FoxCycle $a $cell $color 500})
  $tail=@(foreach($row in 2..3){foreach($cell in $a.Rows[$row]){Convert-FoxCycle $a $cell $color 0 $true $false}})
  $standing=$a.Rows[2][0];$neutral=Convert-FoxCycle $a $standing $color ($standing[3]+1)
  $tail[0]=$neutral;$tail[-1]=$neutral
  $sleep=@($base.sleep);$sleep[0]=$neutral;$wake=@($base.wake);$wake[-1]=$neutral;$jump=@($base.jump);$jump[0]=$neutral;$jump[-1]=$neutral
  $script:foxV18Frames[$color]=@{idle=@($neutral);walk=$walk;run=$run;chase=$run;tail=$tail;sleep=$sleep;wake=$wake;jump=$jump;sit=@($neutral,$neutral,$neutral,$neutral,$neutral)}
  foreach($frames in $script:foxV18Frames[$color].Values){foreach($frame in $frames){$script:foxFrameColors[$frame.GetHashCode()]=$color}}
 }
 return $script:foxV18Frames[$color]
}
