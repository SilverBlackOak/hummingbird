# P0: actual surfaces, uninterrupted ballistic flight, and deferred requests.
$script:foxP0Initialize=${function:Initialize-FoxAutonomyMotionV34}
$script:foxP0Action=${function:Set-FoxActionMotionV34}
$script:foxP0Motion=${function:Update-FoxMotionTravel}
$script:foxP0Pose=${function:Update-FoxPoseMotionV34}
$script:foxP0Appearance=${function:Set-FoxAppearanceDesktop}
function Initialize-FoxAutonomyPhysics {
 & $script:foxP0Initialize
 foreach($pair in @{Grounded=$true;FlightPhase='grounded';VerticalVelocity=0.0;PendingAction=$null;PendingAppearance=$null;LandingUntil=0.0;PreviousAction='idle';DragPressPointer=$null;MotionCorrections=0}.GetEnumerator()){
  $script:fox | Add-Member NoteProperty $pair.Key $pair.Value -Force
 }
}
function Set-FoxAppearance([int]$size,[string]$color,[string]$style){
 if($script:fox.Dragging -or $script:fox.Jump -or $script:fox.FlightPhase -eq 'landing'){
  $script:fox.PendingAppearance=[pscustomobject]@{Size=$size;Color=$color;Style=$style};return
 }
 & $script:foxP0Appearance $size $color $style
}
function Set-FoxActionPhysics([string]$action,[double]$seconds=0){
 $f=$script:fox
 if($f.Jump -or $f.FlightPhase -eq 'landing'){
  $f.PendingAction=[pscustomobject]@{Action=$action;Seconds=$seconds};return
 }
 $f.PreviousAction=$f.Action
 # Never freeze a suspended running frame when movement stops.
 if($action -eq 'idle' -and $f.Action -in @('run','chase','jump')){$f.LastPose=$f.Poses.idle[0]}
 & $script:foxP0Action $action $seconds
}
function Get-FoxLandingSupport([double]$x,[double]$foot){
 return $script:foxSupports | Where-Object {$x -ge $_.X0-.1 -and $x+$script:foxImage.Width -le $_.X1+.1 -and $_.Ground -ge $foot-.5} | Sort-Object Ground | Select-Object -First 1
}
function Start-FoxFlightV40([double]$vx,[double]$vy,[double]$duration=650){
 $f=$script:fox
 & $script:foxP0Action 'jump' ($duration/1000)
 $f.Jump=[pscustomobject]@{Duration=$duration;Vx=$vx;Vy=$vy;Elapsed=0.0;Anticipation=0.0;Ground=$f.Ground}
 $f.Grounded=$false;$f.FlightPhase='ascending';$f.Support=$null;$f.VerticalVelocity=$vy
}
function Start-FoxJump([double]$targetX=[double]::NaN,[double]$ground=[double]::NaN){
 $f=$script:fox;if($f.Jump -or $f.FlightPhase -eq 'landing' -or $f.Rest -or $f.Action -eq 'sleep'){return}
 Update-FoxSupports $true
 $b=Get-FoxBounds;$foot=Get-FoxFoot
 $limit=[Math]::Min(60.0,$script:foxImage.Width*.30)
 $heightLimit=[Math]::Min(35.0,$script:foxImage.Width*.22)
 # Only short local hops. A distant route is rejected, never shortened into an invisible platform.
 if([double]::IsNaN($targetX) -and [double]::IsNaN($ground)){
  $windows=@($script:foxSupports | Where-Object {$_.Kind -eq 'window' -and [Math]::Abs($_.Ground-$f.Ground) -le $heightLimit -and $_.X0 -le $f.X+$limit -and $_.X1-$script:foxImage.Width -ge $f.X-$limit})
  if($windows.Count -and $script:desktopContext.Random.NextDouble() -lt .35){
   $destination=$windows[$script:desktopContext.Random.Next($windows.Count)]
   $ground=$destination.Ground;$targetX=[Math]::Max($destination.X0,[Math]::Min($destination.X1-$script:foxImage.Width,$f.X))
  }
 }
 if([double]::IsNaN($targetX)){
  $targetX=$f.X+$f.Facing*$limit*.60
  if($f.Support){$targetX=[Math]::Max($f.Support.X0,[Math]::Min($f.Support.X1-$script:foxImage.Width,$targetX))}
 }
 $targetX=[Math]::Max($b.Left,[Math]::Min($b.Right-$script:foxImage.Width,$targetX))
 $s=Get-FoxLandingSupport $targetX ($f.Y+$foot-1)
 # Upward routes must refer to a real reachable surface; never invent intermediate steps.
 if(-not [double]::IsNaN($ground)){
  $requested=$script:foxSupports | Where-Object {[Math]::Abs($_.Ground-$ground) -lt 1 -and $targetX -ge $_.X0 -and $targetX+$script:foxImage.Width -le $_.X1} | Select-Object -First 1
  if($requested){$s=$requested}
 }
 if(-not $s){$f.Route=$null;return}
 if([Math]::Abs($targetX-$f.X) -gt $limit -or [Math]::Abs($s.Ground-($f.Y+$foot)) -gt $heightLimit){$f.Route=$null;return}
 $dy=$s.Ground-($f.Y+$foot);$gravity=900.0
 # Keep the entire hop below the local height limit and inside the display.
 $rise=[Math]::Max(0.0,-$dy)
 $clearance=[Math]::Min([Math]::Max(0.0,$heightLimit-$rise),[Math]::Min(20.0,[Math]::Max(0.0,[Math]::Min($f.Y,$s.Ground-$foot)-$b.Top)))
 $vy=-[Math]::Sqrt(2*$gravity*([Math]::Max(0.0,-$dy)+$clearance))
 $time=(-$vy+[Math]::Sqrt([Math]::Max(0.0,$vy*$vy+2*$gravity*$dy)))/$gravity
 if($time -lt .001){$f.Route=$null;return}
 $vx=($targetX-$f.X)/$time
 if([Math]::Abs($vx) -gt 160){$f.Route=$null;return}
 $f.Route=$null;$f.Facing=if($vx -lt 0){-1}else{1}
 Start-FoxFlightV40 $vx $vy ($time*1000)
 $f.Jump.Anticipation=.08;$f.FlightPhase='anticipation';$f.Grounded=$true
}

function Set-FoxRest {
 $f=$script:fox
 if($f.Jump -or $f.FlightPhase -eq 'landing'){$f.PendingAction=[pscustomobject]@{Action='rest';Seconds=0};return}
 $f.Rest=$true;$f.CursorVisit=$null;$f.Route=$null;Set-FoxAction 'sleep' 0
}
function Get-FoxDragPointerV42 {
 if($null -ne $script:foxDragPointerTest){return $script:foxDragPointerTest}
 $cursor=[OverlayNative+POINT]::new()
 if(-not [OverlayNative]::GetCursorPos([ref]$cursor)){
  return [Windows.Point]::new($script:fox.X+$script:fox.Offset.X,$script:fox.Y+$script:fox.Offset.Y)
 }
 return [Windows.Point]::new($cursor.X/$script:dpiScale-$left,$cursor.Y/$script:dpiScale-$top)
}
function Move-FoxDragPhysics($ignoredCachedPoint){
 if(-not $script:foxImage.IsMouseCaptured){return}
 $f=$script:fox;$pointer=Get-FoxDragPointerV42
 $x=$pointer.X-$f.Offset.X;$y=$pointer.Y-$f.Offset.Y
 $press=if($f.DragPressPointer){$f.DragPressPointer}else{[Windows.Point]::new($f.X+$f.Offset.X,$f.Y+$f.Offset.Y)}
 $moved=[Math]::Abs($pointer.X-$press.X) -ge [Windows.SystemParameters]::MinimumHorizontalDragDistance -or [Math]::Abs($pointer.Y-$press.Y) -ge [Windows.SystemParameters]::MinimumVerticalDragDistance
 $hold=-not $f.Jump -and $f.FlightPhase -ne 'landing' -and $script:desktopContext.Clock.Elapsed.TotalMilliseconds-$f.PressAt -ge 500
 if(-not $f.Dragging -and ($moved -or $hold)){
  # An airborne fox can move after the press. Grab its current root, not its old root.
  $x=$f.X+$pointer.X-$press.X;$y=$f.Y+$pointer.Y-$press.Y
  $f.Offset=[Windows.Point]::new($pointer.X-$x,$pointer.Y-$y)
  $f.Dragging=$true;$f.Moving=$false;$f.TravelSpeed=0;$f.Velocity=0
  $f.Jump=$null;$f.Route=$null;$f.CursorVisit=$null
  $f.PendingAction=$null
 }
 if($f.Dragging){
  Set-FoxPosition $x $y
  # Update immediately on mouse move, not only on the animation timer.
  [Windows.Controls.Canvas]::SetLeft($script:foxImage,$f.X)
  [Windows.Controls.Canvas]::SetTop($script:foxImage,$f.Y)
 }
}
function End-FoxDragPhysics {
 # Poll once more while capture is valid so the final release point is current.
 if($script:foxImage.IsMouseCaptured){Move-FoxDrag $null}
 $f=$script:fox;$was=$f.Dragging;$f.Dragging=$false
 if($script:foxImage.IsMouseCaptured){$script:foxImage.ReleaseMouseCapture()}
 if($was){
  $rest=$f.Rest;$f.Jump=$null;$f.Route=$null;$f.CursorVisit=$null
  $f.Velocity=0;$f.TravelSpeed=0;$f.TargetX=$f.X;$f.WalkDisplayX=$f.X;$f.WalkRenderedPose=$null
  $f.WalkStopPhase=$null;$f.WalkStopX=$f.X;$f.WalkSavedTarget=$null;$f.WalkAfter=$null;$f.WalkMode='travel'
  $f.NextCursor=$script:desktopContext.Clock.Elapsed.TotalMilliseconds+20000
  $f.PendingAction=[pscustomobject]@{Action='idle';Seconds=2}
  Update-FoxSupports $true;Start-FoxFlightV40 0 0
  if($rest){$f.PendingAction=[pscustomobject]@{Action='rest';Seconds=0}}
 }
 $f.DragPressPointer=$null
 return $was
}
function Update-FoxMotionPhysics([double]$now,[double]$dt,[double]$cursorX,[double]$cursorY){
 $f=$script:fox;Update-FoxSupports
 if($f.Dragging){return}
 if($f.Jump){
  $j=$f.Jump;$f.Moving=$true;$f.TravelSpeed=[Math]::Abs($j.Vx)
  # Substeps prevent missed platform contact after a delayed UI tick.
  $remaining=[Math]::Min(.25,[Math]::Max(0.0,$dt))
  while($remaining -gt .000001 -and $f.Jump){
   $h=[Math]::Min(.016,$remaining);$remaining-=$h;$oldFoot=$f.Y+(Get-FoxFoot)
   if($j.Anticipation -gt 0){$j.Anticipation-=$h;continue}
   $f.Grounded=$false
   $b=Get-FoxBounds;$x=[Math]::Max($b.Left,[Math]::Min($b.Right-$script:foxImage.Width,$f.X+$j.Vx*$h))
   if([Math]::Abs($x-$f.X-$j.Vx*$h) -gt .01){$j.Vx=0}
   $oldX=$f.X;$oldVy=$j.Vy
   $y=$f.Y+$j.Vy*$h+450*$h*$h;$j.Vy+=900*$h;$j.Elapsed+=$h*1000
   $s=Get-FoxLandingSupport $x $oldFoot
   if($j.Vy -ge 0 -and $s -and $y+(Get-FoxFoot) -ge $s.Ground){
    # Resolve contact inside the integration step instead of overshooting the landing.
    $hitTime=(-$oldVy+[Math]::Sqrt([Math]::Max(0.0,$oldVy*$oldVy+1800*($s.Ground-$oldFoot))))/900
    $hitTime=[Math]::Max(0.0,[Math]::Min($h,$hitTime))
    $contactX=[Math]::Max($s.X0,[Math]::Min($s.X1-$script:foxImage.Width,$oldX+$j.Vx*$hitTime))
    Set-FoxPosition $contactX ($s.Ground-(Get-FoxFoot));$f.Ground=$s.Ground;$f.Support=$s;$f.Jump=$null
    $f.Grounded=$true;$f.VerticalVelocity=0;$f.FlightPhase='landing';$f.LandingUntil=$now+180
    $f.LastPose=$f.Poses.idle[0];$f.Moving=$false;$f.TravelSpeed=0
   }else{
    Set-FoxPosition $x $y;$f.VerticalVelocity=$j.Vy
    $f.FlightPhase=if($j.Vy -lt -25){'ascending'}elseif($j.Vy -le 25){'apex'}else{'descending'}
   }
  };return
 }
 if($f.FlightPhase -eq 'landing'){
  if($now -lt $f.LandingUntil){return}
  $f.FlightPhase='grounded';$f.LastPose=$f.Poses.idle[0]
  if($f.PendingAppearance){$a=$f.PendingAppearance;$f.PendingAppearance=$null;Set-FoxAppearance $a.Size $a.Color $a.Style}
  $next=$f.PendingAction;$f.PendingAction=$null
  if($next){if($next.Action -eq 'rest'){Set-FoxRest}else{Set-FoxAction $next.Action $next.Seconds}}else{Set-FoxAction 'idle' .5}
 }
 # Validate support even when menus, rest, or click pauses are active.
 $foot=$f.Y+(Get-FoxFoot)
 $support=$script:foxSupports | Where-Object {[Math]::Abs($_.Ground-$foot) -le 1 -and $f.X -ge $_.X0-.1 -and $f.X+$script:foxImage.Width -le $_.X1+.1} | Select-Object -First 1
 if(-not $support){$rest=$f.Rest;Start-FoxFlightV40 0 0;if($rest){$f.PendingAction=[pscustomobject]@{Action='rest';Seconds=0}};return}
 $f.Support=$support;$f.Ground=$support.Ground;$f.Grounded=$true
 if($script:foxImage.IsMouseCaptured -or $script:foxMenu.IsOpen -or $now -lt $f.PauseUntil -or $script:appearanceWindow){
  $f.LastPose=$f.Poses.idle[0];$f.Moving=$false;$f.TravelSpeed=0
 }
 & $script:foxP0Motion $now $dt $cursorX $cursorY
}
function Update-FoxPosePhysics([double]$now){
 # Do not let an old idle/walking display cache overwrite the dragged position.
 # Keep the current bitmap steady while the user holds the animal.
 if($script:fox.Dragging){
  [Windows.Controls.Canvas]::SetLeft($script:foxImage,$script:fox.X)
  [Windows.Controls.Canvas]::SetTop($script:foxImage,$script:fox.Y)
  $script:foxZzz.Visibility='Collapsed'
  return
 }
 # Use physical elapsed flight time, not a timer paused by menus or clicks.
 if($script:fox.Jump){$script:fox.Born=$now-$script:fox.Jump.Elapsed}
 & $script:foxP0Pose $now
 # No state may restore an old screen position after an interaction.
 if($script:fox.Action -ne 'walk'){[Windows.Controls.Canvas]::SetLeft($script:foxImage,$script:fox.X)}
 if(-not $script:fox.Jump -and ($script:foxMenu.IsOpen -or $script:foxImage.IsMouseCaptured -or $now -lt $script:fox.PauseUntil -or $script:appearanceWindow) -and $script:fox.Action -notin @('sleep','wake')){
  $script:fox.LastPose=$script:fox.Poses.idle[0]
  $script:foxImage.Source=Get-FoxStyleFrame $script:fox.LastPose $script:companionSettings.BirdStyle
  [Windows.Controls.Canvas]::SetTop($script:foxImage,$script:fox.Y)
 }
 if($script:fox.FlightPhase -eq 'landing'){
  $script:fox.LastPose=$script:fox.Poses.idle[0]
  $script:foxImage.Source=Get-FoxStyleFrame $script:fox.LastPose $script:companionSettings.BirdStyle
  [Windows.Controls.Canvas]::SetTop($script:foxImage,$script:fox.Y)
 }
 if($env:DESKTOP_COMPANIONS_PHYSICS_LOG){
  $f=$script:fox
  ('{0:F0} state={1} previous={2} requested={3} phase={4} grounded={5} vx={6:F2} vy={7:F2} ground={8:F2} asset={9}' -f $now,$f.Action,$f.PreviousAction,$f.PendingAction.Action,$f.FlightPhase,$f.Grounded,$f.TravelSpeed,$f.VerticalVelocity,$f.Ground,$f.LastPose.GetHashCode()) | Add-Content -LiteralPath $env:DESKTOP_COMPANIONS_PHYSICS_LOG
 }
}

# Enforce continuity at the controller boundary, including legacy action code.
$script:foxV43Motion=${function:Update-FoxMotionPhysics}
function Update-FoxMotionPhysicsStep12087([double]$now,[double]$dt,[double]$cursorX,[double]$cursorY){
 $f=$script:fox;$x=$f.X;$y=$f.Y;$width=$script:foxImage.Width;$held=$f.Dragging
 $vy=[Math]::Abs($f.VerticalVelocity)
 & $script:foxV43Motion $now $dt $cursorX $cursorY
 if($held -or $f.Dragging -or $width -ne $script:foxImage.Width){return}
 $maxX=[Math]::Max(4.0,160*[Math]::Max(0.0,$dt)+2)
 $maxY=[Math]::Max(4.0,[Math]::Max($vy,[Math]::Abs($f.VerticalVelocity))*[Math]::Max(0.0,$dt)+450*$dt*$dt+2)
 if([Math]::Abs($f.X-$x) -gt $maxX -or [Math]::Abs($f.Y-$y) -gt $maxY){
  $f.MotionCorrections++
  Set-FoxPosition $x $y
  $f.Ground=$y+(Get-FoxFoot);$f.Support=$null;$f.Route=$null;$f.CursorVisit=$null;$f.Jump=$null
  Start-FoxFlightV40 0 0
  $f.PendingAction=[pscustomobject]@{Action=$(if($f.Rest){'rest'}else{'idle'});Seconds=2}
  $f.NextCursor=$now+20000
 }
}
