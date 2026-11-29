# Remove walking from the active animation set and all action entry points.
# Historical source stays available for rollback. Protected frames are reused.
$script:foxV45FramesBase=${function:Get-FoxFramesArtV34}
$script:foxV45Frames=@{}
function Get-FoxFrames([string]$color){
 if(-not $script:foxV45Frames.ContainsKey($color)){
  $base=& $script:foxV45FramesBase $color;$result=@{}
  foreach($key in $base.Keys){if($key -ne 'walk'){$result[$key]=$base[$key]}}
  $script:foxV45Frames[$color]=$result
 };return $script:foxV45Frames[$color]
}
$script:foxV45ActionBase=${function:Set-FoxActionPhysics}
function Set-FoxActionStationary([string]$action,[double]$seconds=0){
 if($script:fox.Action -in @('walk','settle')){
  # A stale state must not enter the old walking brake path.
  $script:fox.Moving=$false;$script:fox.TravelSpeed=0;$script:fox.Velocity=0
  $script:fox.LastPose=$script:fox.Poses.idle[0];$script:fox.WalkMode='travel';$script:fox.WalkAfter=$null
 }
 if($action -in @('walk','settle')){$action='idle';$seconds=[Math]::Max(2,$seconds)}
 & $script:foxV45ActionBase $action $seconds
}

function Start-FoxSettle {Set-FoxAction 'idle' 1}
$script:foxV45MotionBase=${function:Update-FoxMotionPhysicsStep12087}
function Update-FoxMotionStationary([double]$now,[double]$dt,[double]$cursorX,[double]$cursorY){
 if($script:fox.Action -in @('walk','settle')){Set-FoxAction 'idle' 2}
 & $script:foxV45MotionBase $now $dt $cursorX $cursorY
}
