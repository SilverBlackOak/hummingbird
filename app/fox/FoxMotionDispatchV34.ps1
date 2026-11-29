function Update-FoxMotionTravel([double]$now,[double]$dt,[double]$cursorX,[double]$cursorY){
 $f=$script:fox;$wasMoving=$f.Moving;$f.Moving=$false;$f.TravelSpeed=0
 if($f.Dragging -or $script:foxImage.IsMouseCaptured -or $script:foxMenu.IsOpen -or $now -lt $f.PauseUntil -or $script:appearanceWindow){$f.Born+=$dt*1000;$f.Until+=$dt*1000;return}
 Update-FoxSupports
 if($f.Action -eq 'jump' -and $f.Jump){
  $j=$f.Jump;$t=[Math]::Max(0.0,[Math]::Min(1.0,($now-$f.Born)/$j.Duration));Set-FoxPosition ($j.X+($j.EndX-$j.X)*$t) ($j.Y+($j.EndY-$j.Y)*$t-4*$j.Lift*$t*(1-$t))
  if($t -ge 1){$f.Ground=$j.Ground;$f.Jump=$null;$f.LastPose=$f.Poses.jump[-1];$b=Get-FoxBounds;$f.Support=New-FoxSupport $b.Left $b.Right $f.Ground 'step'
   if($f.Route -and [Math]::Abs($f.Route.Ground-$f.Ground) -lt 2 -and $f.X -ge $f.Route.X0 -and $f.X+$script:foxImage.Width -le $f.Route.X1){$f.Support=$f.Route;$f.Route=$null}
   if(-not $f.Route -and $f.CursorVisit){Set-FoxAction 'chase' 8}else{Set-FoxAction 'idle' .5}
  };return
 }
 if($f.Action -eq 'sleep'){if(-not $f.Rest -and $now -ge $f.Until){Wake-Fox};return}
 if($f.Action -eq 'settle'){if($now -ge $f.Until){$f.LastPose=$f.Poses.idle[0];Set-FoxAction 'idle' 1};return}
 if($f.Rest){return}
 if($f.Action -eq 'wake' -and $now -ge $f.Until){$f.LastPose=$f.Poses.wake[-1]}
 if($f.Support -and $f.Support.Kind -eq 'window'){
  $s=$script:foxWorldRuntime.Supports | Where-Object Handle -eq $f.Support.Handle | Select-Object -First 1
  if(-not $s){$f.Route=(Get-FoxLocalSupports | Where-Object Kind -eq 'floor' | Select-Object -First 1);$f.Support=$null;$f.Until=$now}
  elseif([Math]::Abs($s.Ground-$f.Ground) -gt 3 -or $f.X -lt $s.X0 -or $f.X+$script:foxImage.Width -gt $s.X1){$f.Route=$s;$f.Support=$null;$f.Until=$now}
  else{$f.Support=$s}
 }
 if($f.Route -and $now -ge $f.Until){Start-FoxJump ([Math]::Max($f.Route.X0,[Math]::Min($f.Route.X1-$script:foxImage.Width,$f.X))) $f.Route.Ground;return}
 if($now -ge $f.NextCursor -and -not $f.CursorVisit -and $f.Action -notin @('wake','tail')){Start-FoxCursorVisit $cursorX $cursorY;$f.NextCursor=$now+20000+$script:desktopContext.Random.Next(15000);if($f.Action -eq 'jump'){return}}
 if($now -ge $f.Until){$f.CursorVisit=$null;Choose-FoxActivity;return}
 if($f.Action -eq 'walk'){Invoke-WalkMotionV34 $now $dt;return}
 if($f.Action -in @('walk','run','chase')){
  $limits=Get-FoxMotionLimits
  if($f.CursorVisit){$safe=Get-ScreenPoint ($cursorX-$script:foxImage.Width/2) ($cursorY-(Get-FoxFoot)) $script:foxImage.Width (Get-FoxFoot);$f.TargetX=[Math]::Max($limits[0],[Math]::Min($limits[1],$safe[0]))
   if([Math]::Abs($f.TargetX-$f.X) -lt 14){$f.CursorVisit=$null;$f.NextCursor=$now+20000;Set-FoxAction 'idle' .8;return}
  }
  $dx=$f.TargetX-$f.X
  if([Math]::Abs($dx) -lt 3){$f.TargetX=if($f.Facing -gt 0){$limits[0]}else{$limits[1]};$dx=$f.TargetX-$f.X;if([Math]::Abs($dx) -lt 3){Set-FoxAction 'idle' 1;return}}
  if($now -gt $f.NextSpeed){$f.Speed=if($f.Action -eq 'walk'){54.0}else{150.0};$f.NextSpeed=$f.Until+1}
  # Ease velocity changes so a new speed does not jerk the body or animation.
  $change=600.0*$dt;$f.Velocity+=[Math]::Max(-$change,[Math]::Min($change,$f.Speed-$f.Velocity))
  $f.Facing=if($dx -lt 0){-1}else{1};$old=$f.X;$x=[Math]::Max($limits[0],[Math]::Min($limits[1],$f.X+$f.Facing*[Math]::Min([Math]::Abs($dx),$f.Velocity*$dt)));$y=$f.Ground-(Get-FoxFoot)
  if(Test-FoxAllowed $x $y){
   Set-FoxPosition $x $y;$distance=[Math]::Abs($f.X-$old);$f.Moving=$distance -gt .01;$f.TravelSpeed=$distance/[Math]::Max(.001,$dt);$gait=if($f.Action -eq 'walk'){$f.Poses.walk}else{$f.Poses.run}
   if($f.Moving){
    if(-not $wasMoving){$f.Stride=Find-FoxEntryPhase $f.LastPose $gait}
    # Compact complete-frame gait follows distance; stopped motion never pedals.
    $phaseCount=if($f.Action -eq 'walk'){12}else{10}
    # 54 px/s × .96 s walk and 150 px/s × .80 s ten-frame lope.
    $length=$script:foxImage.Width*$(if($f.Action -eq 'walk'){.3456}else{.80})
    $f.Stride+=$distance/$length*$phaseCount
   }
  }
  else{Start-FoxSettle}
 }
}


