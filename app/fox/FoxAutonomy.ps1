# Grounded autonomy overrides the v12 motion implementation; UI/lifecycle stay shared.
Add-Type @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class FoxWindows {
 public struct R { public int Left,Top,Right,Bottom; }
 public sealed class Surface { public long Handle; public R Rect; }
 delegate bool Callback(IntPtr h,IntPtr p);
 [DllImport("user32.dll")] static extern bool EnumWindows(Callback cb,IntPtr p);
 [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
 [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
 [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
 [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h,int n);
 [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out R r);
 [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h,int attr,out int v,int size);
 public static Surface[] Read(long exclude,long editor){
  var list=new List<Surface>();EnumWindows(delegate(IntPtr h,IntPtr p){
   if(h.ToInt64()==exclude||h.ToInt64()==editor||!IsWindowVisible(h)||IsIconic(h)||GetWindowTextLength(h)==0||(GetWindowLong(h,-20)&0x80)!=0)return true;
   int cloaked;try{if(DwmGetWindowAttribute(h,14,out cloaked,4)==0&&cloaked!=0)return true;}catch(DllNotFoundException){}
   R r;if(GetWindowRect(h,out r)&&r.Right-r.Left>=180&&r.Bottom-r.Top>=120)list.Add(new Surface{Handle=h.ToInt64(),Rect=r});return list.Count<30;
  },IntPtr.Zero);return list.ToArray();
 }
}
'@
function Initialize-FoxAutonomyGround {
 $properties=@{Stride=0.0;TravelSpeed=0.0;Speed=90.0;Velocity=0.0;LastPose=$null;NextSpeed=0.0;NextCursor=20000.0;CursorVisit=$null;Support=$null;Route=$null;Moving=$false;LastMotion=0.0;SupportPoll=0.0;WakeFrom=0}
 foreach($key in $properties.Keys){$script:fox | Add-Member NoteProperty $key $properties[$key] -Force}
 $script:foxSupports=@();$script:foxSurfaceTest=$null
 $script:fox.NextCursor=20000+$script:desktopContext.Random.Next(15000)
}
function Get-FoxFoot {return $script:foxImage.Height*164/180}
function Set-FoxPosition([double]$x,[double]$y){
 # The final 16 bitmap rows are transparent padding, not the animal's active area.
 $point=Get-ScreenPoint $x $y $script:foxImage.Width (Get-FoxFoot);$script:fox.X=$point[0];$script:fox.Y=$point[1]
 [Windows.Controls.Canvas]::SetLeft($script:foxImage,$script:fox.X);[Windows.Controls.Canvas]::SetTop($script:foxImage,$script:fox.Y)
}
function New-FoxSupport([double]$x0,[double]$x1,[double]$ground,[string]$kind,[long]$handle=0){return [pscustomobject]@{X0=$x0;X1=$x1;Ground=$ground;Kind=$kind;Handle=$handle}}
function Update-FoxSupports([bool]$force=$false){
 $now=$script:desktopContext.Clock.Elapsed.TotalMilliseconds
 if(-not $force -and $now -lt $script:fox.SupportPoll){return};$script:fox.SupportPoll=$now+1000
 $editor=if($script:appearanceWindow){[Windows.Interop.WindowInteropHelper]::new($script:appearanceWindow).Handle.ToInt64()}else{0L}
 $surfaces=if($null -ne $script:foxSurfaceTest){$script:foxSurfaceTest}else{[FoxWindows]::Read($script:foxHandle.ToInt64(),$editor)}
 $script:foxSupports=@(foreach($display in $screens){$b=$display.Bounds;$x0=$b.Left-$left;$x1=$b.Right-$left;$bottom=$b.Bottom-$top
  New-FoxSupport $x0 $x1 $bottom 'floor'
  foreach($surface in $surfaces){$r=$surface.Rect;$sx=[Math]::Max($x0,$r.Left/$script:dpiScale-$left);$ex=[Math]::Min($x1,$r.Right/$script:dpiScale-$left);$y=$r.Bottom/$script:dpiScale-$top
   if($ex-$sx -ge $script:foxImage.Width -and $y -ge $b.Top-$top+(Get-FoxFoot) -and $y -le $bottom-20){New-FoxSupport $sx $ex $y 'window' $surface.Handle}
  }
 })
}
function Get-FoxLocalSupports {
 Update-FoxSupports;$b=Get-FoxBounds
 return @($script:foxSupports | Where-Object {$_.X0 -ge $b.Left-1 -and $_.X1 -le $b.Right+1})
}
function Get-FoxGrounds($bounds){return ,@($bounds.Bottom,$bounds.Bottom,$bounds.Bottom)}
function Get-FoxMotionLimits {
 $b=Get-FoxBounds;$s=$script:fox.Support
 if($s){return ,@([Math]::Max($b.Left,$s.X0),[Math]::Min($b.Right-$script:foxImage.Width,$s.X1-$script:foxImage.Width))}
 return ,@($b.Left,($b.Right-$script:foxImage.Width))
}
function Set-FoxActionGround([string]$action,[double]$seconds=0){
 if($action -eq 'tail'){$action='idle';$seconds=2}
 $f=$script:fox;$previousAction=$f.Action;$velocity=$f.TravelSpeed
 $f.Action=$action;$f.Born=$script:desktopContext.Clock.Elapsed.TotalMilliseconds;$f.Until=$f.Born+$seconds*1000;$f.Moving=$false;$f.TravelSpeed=0
 $f.Velocity=if($previousAction -in @('walk','run','chase') -and $action -in @('walk','run','chase')){$velocity}else{0.0}
 if($action -in @('walk','run','chase')){
  $limits=Get-FoxMotionLimits;$f.TargetX=$limits[0]+$script:desktopContext.Random.NextDouble()*[Math]::Max(0.0,$limits[1]-$limits[0])
  # Cute-natural baseline: a relaxed walk at 54 px/s and a lope at 150 px/s.
  # Keep speed stable so paw timing does not change halfway through a stride.
  $f.Speed=if($action -eq 'walk'){54.0}else{150.0};$f.NextSpeed=$f.Until+1
  $gait=if($action -eq 'walk'){$f.Poses.walk}else{$f.Poses.run}
  # Start a new gait at its closest complete pose, not an arbitrary phase reset.
  $f.Stride=Find-FoxEntryPhase $f.LastPose $gait
 }
 Update-FoxMenus
}
function Start-FoxSettleGround {
 $f=$script:fox
 if($f.Action -notin @('walk','run','chase')){Set-FoxAction 'idle' 1;return}
 # Six short frames bring the gait back to the shared four-paw stand.
 $f.Action='settle';$f.Born=$script:desktopContext.Clock.Elapsed.TotalMilliseconds;$f.Until=$f.Born+480;$f.Moving=$false;$f.TravelSpeed=0;$f.Velocity=0
}

function Start-FoxCursorVisit([double]$cursorX,[double]$cursorY){
 $f=$script:fox;if($f.Rest -or $f.Action -eq 'sleep'){return}
 # Same live pointer centering, arrival threshold and twenty-second cooldown as the bird.
 $safe=Get-ScreenPoint ($cursorX-$script:foxImage.Width/2) ($cursorY-(Get-FoxFoot)) $script:foxImage.Width (Get-FoxFoot)
 $f.CursorVisit=[pscustomobject]@{X=$safe[0];Y=$safe[1];Born=$script:desktopContext.Clock.Elapsed.TotalMilliseconds}
 Set-FoxAction 'chase' 8
 $near=Get-FoxLocalSupports | Sort-Object { [Math]::Abs($_.Ground-$cursorY)+[Math]::Max(0.0,$_.X0-$cursorX)+[Math]::Max(0.0,$cursorX-$_.X1) } | Select-Object -First 1
 if($near -and [Math]::Abs($near.Ground-$f.Ground) -gt 3){$f.Route=$near;Start-FoxJump ([Math]::Max($near.X0,[Math]::Min($near.X1-$script:foxImage.Width,$safe[0]))) $near.Ground}
}


function Wake-Fox {
 $f=$script:fox;if($f.Action -ne 'sleep'){return};$f.Rest=$false;Set-FoxAction 'wake' 2.4;$f.NextCursor=$f.Born+20000
}
function Update-FoxMenus {
 if(-not $script:foxMenu -or -not $script:foxWake){return};$sleep=$script:fox.Action -eq 'sleep'
 $script:foxWake.Visibility=if($sleep){'Visible'}else{'Collapsed'};$script:foxWake.IsEnabled=$sleep;$script:foxTrayWake.Visible=$sleep;$script:foxTrayWake.Enabled=$sleep
 if($script:foxRestEntry){$script:foxRestEntry.IsEnabled=-not $sleep;$script:foxTrayRest.Enabled=-not $sleep}
}
function New-FoxSleepLetters {
 $layer=[Windows.Controls.Canvas]::new();$layer.Width=130;$layer.Height=75;$layer.IsHitTestVisible=$false
 foreach($size in @(18,25,32)){
  $letter=[Windows.Controls.TextBlock]::new();$letter.Text='Z';$letter.FontFamily=[Windows.Media.FontFamily]::new('Consolas');$letter.FontSize=$size;$letter.FontWeight='Bold';$letter.Foreground=[Windows.Media.Brushes]::White
  $shadow=[Windows.Media.Effects.DropShadowEffect]::new();$shadow.Color=[Windows.Media.Colors]::Black;$shadow.BlurRadius=0;$shadow.ShadowDepth=2;$letter.Effect=$shadow;$layer.Children.Add($letter) | Out-Null
 };return $layer
}
function Get-FoxSleepLetterLayout($f,[double]$now){
 # Anchor to the curled fox's head inside its transparent bitmap, not the
 # outer left edge. Mirror the drift, but never mirror the text glyphs.
 $headX=$f.X+$script:foxImage.Width*$(if($f.Facing -gt 0){.64}else{.36})
 $headY=$f.Y+$script:foxImage.Height*.60
 $x=if($f.Facing -gt 0){$headX+10}else{$headX-106}
 $point=Get-ScreenPoint $x ($headY-62) 130 75
 $letters=@(foreach($i in 0..2){$phase=($now/1100+$i*.25)%1
  $drift=$i*26+$phase*14
  $glyphWidth=@(18,25,32)[$i]*.6
  [pscustomobject]@{X=$(if($f.Facing -gt 0){$drift}else{96-$drift-$glyphWidth});Y=38-$i*12-$phase*18;Opacity=.3+.7*[Math]::Sin($phase*[Math]::PI)}
 })
 return [pscustomobject]@{X=$point[0];Y=$point[1];Letters=$letters}
}
function Update-FoxPoseGround([double]$now){
 $f=$script:fox;$age=[Math]::Max(0.0,$now-$f.Born);$p=$f.Poses;$frames=$p.idle;$index=0
 # A stationary animal keeps the exact displayed bitmap, not another model.
 if($f.LastPose -and ($f.Action -eq 'idle' -or ($f.Action -in @('walk','run','chase') -and -not $f.Moving))){$frames=@($f.LastPose)}
 switch($f.Action){
  'sleep'{$frames=$p.sleep;$index=[Math]::Min($frames.Count-1,[int][Math]::Floor($age/2100*$frames.Count))}
  'wake'{$frames=$p.wake;$index=[Math]::Min($frames.Count-1,[int][Math]::Floor($age/2400*$frames.Count))}
  'jump'{$frames=$p.jump;$duration=if($f.Jump){$f.Jump.Duration}else{650};$index=[Math]::Min($frames.Count-1,[int][Math]::Floor($age/$duration*$frames.Count))}
  'settle'{$frames=$p.walk;$settle=@(3,2,1,0,0,0);$index=$settle[[Math]::Min($settle.Count-1,[int][Math]::Floor($age/80))]}
  {$_ -in @('walk','run','chase')} {
   if($f.Moving){
    # A walk is a four-beat lateral sequence with held contact poses. The lope
    # has a compact gather, a stretch, and a brief airborne return.
    if($f.Action -eq 'walk'){$frames=$p.walk;$order=@(0,0,1,2,2,3,3,4,5,5,0,0)}else{$frames=$p.run;$order=0..9}
    $index=$order[[int][Math]::Floor($f.Stride)%$order.Count]
   }
  }
 }
 $f.LastPose=$frames[$index]
 $script:foxImage.Source=Get-FoxStyleFrame $f.LastPose $script:companionSettings.BirdStyle
 $bob=0.0
 if($f.Action -eq 'walk' -and $f.Moving){$bob=$script:foxImage.Height*.022*[Math]::Sin($f.Stride/12*2*[Math]::PI)}
 elseif($f.Action -in @('run','chase') -and $f.Moving){
  # medium → low → lowest → rising → high → highest → high → medium → low → medium
  $runProfile=@(0,.45,.80,.30,-.45,-.80,-.45,0,.35,.10)
  $bob=$script:foxImage.Height*.070*$runProfile[[int][Math]::Floor($f.Stride)%$runProfile.Count]
 }
 # Keep the original mirror transform for sleep/layout consumers. The bob is a
 # transient canvas offset, so it never changes the fox's collision ground.
 $script:foxImage.RenderTransform=[Windows.Media.ScaleTransform]::new($f.Facing,1)
 [Windows.Controls.Canvas]::SetTop($script:foxImage,$f.Y+$bob)
 $script:foxZzz.Visibility=if($f.Action -eq 'sleep' -and $age -gt 1500){'Visible'}else{'Collapsed'}
 $z=Get-FoxSleepLetterLayout $f $now
 [Windows.Controls.Canvas]::SetLeft($script:foxZzz,$z.X);[Windows.Controls.Canvas]::SetTop($script:foxZzz,$z.Y)
 for($i=0;$i -lt 3;$i++){$letter=$script:foxZzz.Children[$i];[Windows.Controls.Canvas]::SetLeft($letter,$z.Letters[$i].X);[Windows.Controls.Canvas]::SetTop($letter,$z.Letters[$i].Y);$letter.Opacity=$z.Letters[$i].Opacity}
}
function Update-FoxMotionGround([double]$now,[double]$dt,[double]$cursorX,[double]$cursorY){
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
  $s=$script:foxSupports | Where-Object Handle -eq $f.Support.Handle | Select-Object -First 1
  if(-not $s){$f.Route=(Get-FoxLocalSupports | Where-Object Kind -eq 'floor' | Select-Object -First 1);$f.Support=$null;$f.Until=$now}
  elseif([Math]::Abs($s.Ground-$f.Ground) -gt 3 -or $f.X -lt $s.X0 -or $f.X+$script:foxImage.Width -gt $s.X1){$f.Route=$s;$f.Support=$null;$f.Until=$now}
  else{$f.Support=$s}
 }
 if($f.Route -and $now -ge $f.Until){Start-FoxJump ([Math]::Max($f.Route.X0,[Math]::Min($f.Route.X1-$script:foxImage.Width,$f.X))) $f.Route.Ground;return}
 if($now -ge $f.NextCursor -and -not $f.CursorVisit -and $f.Action -notin @('wake','tail')){Start-FoxCursorVisit $cursorX $cursorY;$f.NextCursor=$now+20000+$script:desktopContext.Random.Next(15000);if($f.Action -eq 'jump'){return}}
 if($now -ge $f.Until){$f.CursorVisit=$null;Choose-FoxActivity;return}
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
