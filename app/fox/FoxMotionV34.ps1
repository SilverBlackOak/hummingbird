$script:foxV34Initialize=${function:Initialize-FoxAutonomyMotionV30}
$script:foxV34Settle=${function:Start-FoxSettleGround}
function Initialize-FoxAutonomyMotionV34 {
 & $script:foxV34Initialize
 foreach($key in @('WalkMode','WalkStopPhase','WalkStopX','WalkAfter','WalkHoldUntil','WalkSavedTarget','WalkEntryPhase','WalkEntryUntil','WalkBlockedAt','WalkLand','WalkDisplayX','WalkRenderedPose')){
  $script:fox|Add-Member NoteProperty $key $null -Force
 }
 $script:fox.WalkMode='travel'
 $script:fox.WalkLand=0.0
}
function Set-FoxActionMotionV34([string]$action,[double]$seconds=0){
 $f=$script:fox;$old=$f.Action
 if($action -eq 'idle' -and $old -eq 'walk' -and $f.Moving){Start-WalkBrakeV34 'idle';return}
 & $script:foxV30SetAction $action $seconds
 if($action -eq 'walk'){
  $f.Speed=$script:foxImage.Width*[FoxWalkV34]::Stride/128/1.12;$f.WalkMode='travel'
  if($old -ne 'walk'){
   # Resume a balanced stopped walk at the same continuous phase.
   if(-not $f.WalkStopPhase){$f.WalkPhaseV30=.19375;$f.WalkMode='entry'}
   $f.WalkEntryPhase=$f.WalkPhaseV30;$f.WalkEntryUntil=$f.Born+900
  }
 }
}

function Start-WalkBrakeV34([string]$after){
 $f=$script:fox;if($f.WalkMode -ne 'travel'){return}
 $phase=$f.WalkPhaseV30;$target=[Math]::Ceiling(($phase-.19375)/.5+.000001)*.5+.19375
 $f.WalkStopPhase=$target;$f.WalkStopX=$f.X+$f.Facing*($target-$phase)*$script:foxImage.Width*[FoxWalkV34]::Stride/128
 $limits=Get-FoxMotionLimits;$f.WalkStopX=[Math]::Max($limits[0],[Math]::Min($limits[1],$f.WalkStopX))
 $f.WalkSavedTarget=$f.TargetX;$f.WalkAfter=$after;$f.WalkMode='brake'
}
function Invoke-WalkMotionV34([double]$now,[double]$dt){
 $f=$script:fox;$limits=Get-FoxMotionLimits;$scale=$script:foxImage.Width/128;$stride=[FoxWalkV34]::Stride*$scale
 if($f.WalkMode -eq 'entry'){
  $f.Moving=$false;$f.Velocity=0;$f.TravelSpeed=0
  if($now -ge $f.WalkEntryUntil){$f.WalkMode='travel'}else{return}
 }
 $dx=$f.TargetX-$f.X;$desired=if($dx -lt 0){-1}else{1}
 if($f.WalkMode -eq 'travel' -and ($desired -ne $f.Facing -or [Math]::Abs($dx) -lt $stride*.60)){Start-WalkBrakeV34 'turn'}
 if($f.WalkMode -eq 'hold'){
  $f.Velocity=0;$f.TravelSpeed=0;$f.Moving=$false;$f.Until+=$dt*1000
  if($f.WalkBlockedAt){$f.WalkLand=[Math]::Min(1,($now-$f.WalkBlockedAt)/220)}
  if($now -ge $f.WalkHoldUntil){
   if($f.WalkAfter -eq 'idle'){$f.WalkMode='travel';& $script:foxV30SetAction 'idle' 1;return}
   if($f.WalkAfter -eq 'flip'){
    $f.WalkMode='travel';$f.WalkAfter=$null
   }else{
    # Orientation changes only at zero speed with all four paws down.
    $f.Facing=-$f.Facing;$f.TargetX=if($f.Facing -gt 0){$limits[1]}else{$limits[0]}
    $f.WalkAfter='flip';$f.WalkHoldUntil=$now+120
   }
  };return
 }
 $remaining=if($f.WalkMode -eq 'brake'){[Math]::Abs($f.WalkStopX-$f.X)}else{[Math]::Abs($dx)}
 $wanted=if($f.WalkMode -eq 'brake'){[Math]::Min($f.Speed,[Math]::Sqrt(2*80*$remaining))}else{$f.Speed}
 $change=80*$dt;$f.Velocity+=[Math]::Max(-$change,[Math]::Min($change,$wanted-$f.Velocity))
 $step=[Math]::Min($remaining,$f.Velocity*$dt);$old=$f.X;$x=[Math]::Max($limits[0],[Math]::Min($limits[1],$old+$f.Facing*$step));$y=$f.Ground-(Get-FoxFoot)
 if(Test-FoxAllowed $x $y){
  Set-FoxPosition $x $y;$distance=[Math]::Abs($f.X-$old);$f.Moving=$distance -gt .001;$f.TravelSpeed=$distance/[Math]::Max(.001,$dt)
  $f.WalkPhaseV30+=$distance/$stride
 }else{
  $f.Velocity=0;$f.Moving=$false;$f.WalkMode='hold';$f.WalkAfter='idle';$f.WalkHoldUntil=$now+240;$f.WalkBlockedAt=$now
 }
 if($f.WalkMode -eq 'brake' -and ($remaining -le $step+.001 -or $remaining -lt .01)){
  $f.WalkMode='hold';$f.WalkHoldUntil=$now+160;$f.Moving=$false;$f.Velocity=0;$f.TravelSpeed=0
  if([Math]::Abs($f.WalkPhaseV30-$f.WalkStopPhase) -lt .01){$f.WalkPhaseV30=$f.WalkStopPhase}
  else{$f.WalkBlockedAt=$now;$f.WalkHoldUntil=$now+240}
 }
}
function Update-FoxPoseMotionV34([double]$now){
 $f=$script:fox
 & $script:foxV30Pose $now
 if($f.Action -eq 'walk'){
  if($f.WalkMode -eq 'entry'){
   $amount=[Math]::Max(0,[Math]::Min(1,1-($f.WalkEntryUntil-$now)/900))
   $f.LastPose=Get-FoxWalkFrameV34 $f.WalkEntryPhase 0 $amount;$script:foxImage.Source=Get-FoxStyleFrame $f.LastPose $script:companionSettings.BirdStyle
  }elseif($f.Moving -or $f.WalkMode -eq 'hold'){
   $land=$f.WalkLand
   if($f.WalkEntryUntil -and $now -lt $f.WalkEntryUntil){$land*=[Math]::Max(0,($f.WalkEntryUntil-$now)/260)}
   elseif($f.WalkMode -eq 'travel'){$f.WalkLand=0;$f.WalkBlockedAt=$null;$land=0}
   $f.LastPose=Get-FoxWalkFrameV34 $f.WalkPhaseV30 $land;$script:foxImage.Source=Get-FoxStyleFrame $f.LastPose $script:companionSettings.BirdStyle
  }
  [Windows.Controls.Canvas]::SetTop($script:foxImage,$f.Y)
  $scale=$script:foxImage.Width/128;$f.WalkDisplayX=[Math]::Round($f.X/$scale)*$scale
  [Windows.Controls.Canvas]::SetLeft($script:foxImage,$f.WalkDisplayX);$f.WalkRenderedPose=$f.LastPose
 }elseif($f.Action -eq 'idle' -and $f.WalkRenderedPose -and [object]::ReferenceEquals($f.LastPose,$f.WalkRenderedPose)){
  $scale=$script:foxImage.Width/128;$f.WalkDisplayX=[Math]::Round($f.X/$scale)*$scale
  [Windows.Controls.Canvas]::SetLeft($script:foxImage,$f.WalkDisplayX)
 }else{
  [Windows.Controls.Canvas]::SetLeft($script:foxImage,$f.X)
 }
}
