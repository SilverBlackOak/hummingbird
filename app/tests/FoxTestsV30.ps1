# Reuse the native v22 appearance/Rest/switch driver, replace its old gait
# assumptions with correction-specific assertions and pixel evidence.
$script:foxV30LegacyTests=${function:Start-FoxTests}
function Start-FoxTests {
 $script:foxV30NativeStep=0;$script:foxV30Contacts=@{}
 $script:foxV30NativeTimer=[Windows.Threading.DispatcherTimer]::new();$script:foxV30NativeTimer.Interval=[timespan]::FromMilliseconds(50)
 $script:foxV30NativeTimer.Add_Tick({try{
  $f=$script:fox;$step=$script:foxV30NativeStep
  if($step -eq 0){
   Set-FoxAppearance 1 'Orange' 'Crystal';Reset-FoxTestFloor;Set-FoxAction 'walk' 30;$b=Get-FoxBounds;$f.TargetX=$b.Right-$script:foxImage.Width;$script:foxV30NativeX=$f.X;$script:foxV30NativeTravel=0.0
  }elseif($step -eq 20){$f.TargetX=(Get-FoxBounds).Left}
  if($step -gt 1 -and $f.Action -eq 'walk' -and $f.Moving){
   $script:foxV30NativeTravel+=[Math]::Abs($f.X-$script:foxV30NativeX);$script:foxV30NativeX=$f.X
   $scale=$script:foxImage.Width/128
   foreach($leg in 0..3){
    $p=[FoxCorrectionsV30]::Paw($leg,$f.WalkPhaseV30);$contact=[Math]::Floor($f.WalkPhaseV30-$leg*.25)
    if($p[2] -eq 1){
     $actual=[FoxCorrectionsV30]::ActualPaw($script:foxV30Models[$script:companionSettings.Palette],$leg,$f.WalkPhaseV30)
     $world=$f.X+$(if($f.Facing -gt 0){$actual[0]*$scale}else{$script:foxImage.Width-$actual[0]*$scale})
     $previous=$script:foxV30Contacts[$leg]
     if($previous -and $previous.Cycle -eq $contact -and $previous.Facing -eq $f.Facing){Assert-Refinement ([Math]::Abs($world-$previous.X) -le $scale+.0001) 'Live support paw slid while its contact was held.'}
     else{$script:foxV30Contacts[$leg]=[pscustomobject]@{Cycle=$contact;Facing=$f.Facing;X=$world}}
    }else{$script:foxV30Contacts.Remove($leg)}
   }
  }
  if($step -in @(5,15,25,35)){Save-FoxDetailPreview $script:foxWindow ('DesktopCompanions_v30-live-walk-'+$step)}
  if($step -ge 39){
   Assert-Refinement ($f.WalkPhaseV30 -gt .5 -and $script:foxV30NativeTravel -gt 20) ('Live walk did not advance: phase='+$f.WalkPhaseV30+' distance='+$script:foxV30NativeTravel)
   $script:foxV30NativeTimer.Stop();[Console]::WriteLine('PASS: live native walk in both headings preserves textured ground contacts and produces runtime snapshots.');& $script:foxV30LegacyTests
  }
  $script:foxV30NativeStep++
 }catch{[Console]::Error.WriteLine($_.ToString()+"`n"+$_.ScriptStackTrace);$script:foxV30NativeTimer.Stop();$script:foxWindow.Close();[Environment]::Exit(1)}})
 $script:foxV30NativeTimer.Start()
}
function Test-FoxCore {
 foreach($coat in @('Silver','Ivory','Orange','Crimson','Teal')){
  $p=Get-FoxFrames $coat;$old=& $script:foxV30Base $coat;$silver=& $script:foxV30Base 'Silver'
  $master=Get-FoxCycleBytes $old.idle[0];$allowed=$master+(Get-FoxCycleBytes $old.walk[1])
  Assert-Refinement ($p.idle[0] -eq $old.idle[0] -and (Get-MenuFoxImage $coat 'Crystal').Source -eq $old.idle[0]) 'Approved idle/menu model changed.'
  Assert-Refinement ($p.walk.Count -eq 8 -and $p.run.Count -eq 10) 'Walk/run frame count is incorrect.'
  foreach($state in @('tail','sleep','wake','jump','sit')){
   for($i=0;$i -lt $old[$state].Count;$i++){Assert-Refinement ($old[$state][$i] -eq $p[$state][$i]) ('Out-of-scope pose changed: '+$state)}
  }
  foreach($i in 0..7){
   $bytes=Get-FoxCycleBytes $p.walk[$i]
   Assert-Refinement ([FoxCorrectionsV30]::Opaque($bytes) -and [FoxPaletteV15]::IsCrisp($bytes,256,180)) 'Walk alpha/pixel clusters are contaminated.'
   Assert-Refinement ([FoxCorrectionsV30]::InPalette($bytes,$allowed)) 'Walk has a new colour.'
   Assert-Refinement ([FoxCorrectionsV30]::LockedBody($bytes,$master)) 'Head/torso proportions or markings changed.'
   Assert-Refinement ([FoxCorrectionsV30]::Components($bytes) -eq 1) ('Detached walk pixels: '+$coat+' frame '+$i)
   $retro=Get-FoxStyleFrame $p.walk[$i] 'Retro Pixel';$small=New-Object byte[] (64*45*4);$retro.CopyPixels($small,256,0)
   Assert-Refinement ([FoxCorrectionsV30]::Opaque($small) -and [FoxCorrectionsV30]::InPalette($small,$allowed)) 'Retro walk introduced alpha or palette contamination.'
  }
  foreach($i in 0..63){
   $bytes=[FoxCorrectionsV30]::Walk($script:foxV30Models[$coat],($i/64.0))
   Assert-Refinement ([FoxCorrectionsV30]::Opaque($bytes) -and [FoxCorrectionsV30]::LockedBody($bytes,$master) -and [FoxCorrectionsV30]::Components($bytes) -eq 1) ('Continuous walk develops ghost pixels, a body change, or detached limbs: '+$coat+' phase '+$i)
  }
  foreach($leg in 0..3){
   $phase=$leg*.25;$world=@();$mass=$null
   foreach($i in 0..60){
    $t=$i/100.0;$paw=[FoxCorrectionsV30]::ActualPaw($script:foxV30Models[$coat],$leg,($phase+$t))
    if($null -eq $mass){$mass=$paw[2]}
    Assert-Refinement ($paw[2] -eq $mass -and $paw[1] -eq 82) 'Original paw texture shrinks or leaves ground during support.'
    $world+=($phase+$t)*[FoxCorrectionsV30]::Stride+$paw[0]
   }
   $drift=($world | Measure-Object -Maximum).Maximum-($world | Measure-Object -Minimum).Minimum
   Assert-Refinement ($drift -le 1.00001) ('Actual textured paw slides: '+$coat+' leg '+$leg+' drift '+$drift)
  }
  foreach($i in 0..9){
   $bytes=Get-FoxCycleBytes $p.run[$i];$canonical=Get-FoxCycleBytes $silver.run[$i]
   Assert-Refinement ([FoxCorrectionsV30]::SameAlpha($bytes,$canonical) -and [FoxCorrectionsV30]::Opaque($bytes)) 'Run silhouette/alpha changed.'
   $expected=[FoxCorrectionsV30]::CleanRun($canonical,([FoxCoatV22]::Map($canonical,$coat)),(Get-FoxCycleBytes $silver.idle[0]),$master)
   Assert-Refinement ([FoxCorrectionsV30]::PixelKey($bytes) -eq [FoxCorrectionsV30]::PixelKey($expected)) 'Run did not use the canonical palette path.'
   Assert-Refinement ([FoxCorrectionsV30]::ProtectedRunPixels($bytes,([FoxCoatV22]::Map($canonical,$coat)),$canonical)) 'Protected run markings changed.'
   $retro=Get-FoxStyleFrame $p.run[$i] 'Retro Pixel';$small=New-Object byte[] (64*45*4);$retro.CopyPixels($small,256,0)
   Assert-Refinement ([FoxCorrectionsV30]::Opaque($small)) 'Retro run introduced partial alpha.'
  }
 }
 # Exact contact order at frames 0, 2, 4, 6, with passing poses between.
 foreach($leg in 0..3){
  $phase=$leg*.25;$start=[FoxCorrectionsV30]::Paw($leg,$phase);$before=[FoxCorrectionsV30]::Paw($leg,($phase-.00001))
  Assert-Refinement ($start[2] -eq 1 -and $before[2] -eq 0) 'Four-beat contact ordering failed.'
  foreach($i in 0..127){
   $joints=[FoxCorrectionsV30]::Joints($leg,($i/128.0));$rx=@(53,80,57,76)[$leg]
   $upper=[Math]::Sqrt([Math]::Pow($joints[0]-$rx,2)+[Math]::Pow($joints[1]-60,2))
   $lower=[Math]::Sqrt([Math]::Pow($joints[2]-$joints[0],2)+[Math]::Pow($joints[3]-$joints[1],2))
   Assert-Refinement ([Math]::Abs($upper-$joints[4]) -lt .000001 -and [Math]::Abs($lower-$joints[5]) -lt .000001) 'A walking limb segment changed length.'
  }
  foreach($width in @(128,150,192,210,256,270)){foreach($heading in @(-1,1)){
   $world=@(foreach($u in 0..60){$t=$u/100.0;$paw=[FoxCorrectionsV30]::RenderedPaw($leg,($phase+$t));$scale=$width/128.0
    Assert-Refinement ($paw[1] -eq 82 -and $paw[2] -eq 14) 'Planted paw height or original paw mass changed.'
    $heading*(($phase+$t)*[FoxCorrectionsV30]::Stride+$paw[0])*$scale
   })
   $span=($world | Measure-Object -Maximum).Maximum-($world | Measure-Object -Minimum).Minimum
   Assert-Refinement ($span -le $width/128.0+.00001) ('Rendered support paw drift exceeds one logical pixel: '+$span)
  }}
 }
 foreach($size in 0..2){
  Set-FoxAppearance $size 'Orange' 'Crystal';Reset-FoxTestFloor;$f=$script:fox;$b=Get-FoxBounds
  Set-FoxAction 'walk' 30;$f.TargetX=$b.Right-$script:foxImage.Width;$f.Velocity=$f.Speed;$now=$f.Born;$phase=$f.WalkPhaseV30;$x=$f.X
  Update-FoxMotion ($now+25) .025 0 $f.Ground;Update-FoxPose ($now+25)
  $distance=$f.X-$x;$expected=$distance/($script:foxImage.Width*[FoxCorrectionsV30]::Stride/128)
  Assert-Refinement ($f.Moving -and [Math]::Abs($f.WalkPhaseV30-$phase-$expected) -lt .00001) 'Walk phase does not follow actual distance.'
  Assert-Refinement ([Windows.Controls.Canvas]::GetTop($script:foxImage) -eq $f.Y) 'Whole-body bounce moved planted paws.'
  $held=$script:foxImage.Source;$phase=$f.WalkPhaseV30;$f.PauseUntil=$now+3000
  Update-FoxMotion ($now+50) .025 0 0;Update-FoxPose ($now+50)
  Assert-Refinement ($f.WalkPhaseV30 -eq $phase -and $script:foxImage.Source -eq $held) 'Paused walk pedals or changes its model.'
 }
 Set-FoxAppearance 1 'Silver' 'Crystal';Reset-FoxTestFloor;$f=$script:fox
 Set-FoxAction 'run' 30;$f.Moving=$true;foreach($i in 0..9){$f.Stride=$i;Update-FoxPose ($f.Born+100);Assert-Refinement ($f.LastPose -eq $f.Poses.run[$i]) 'Approved run order/timing changed.'}
 $f.Facing=-1;Set-FoxRest;Update-FoxPose ($f.Born+3000)
 Assert-Refinement ($f.Action -eq 'sleep' -and $script:foxZzz.Visibility -eq 'Visible' -and $script:foxImage.RenderTransform.ScaleX -eq -1) 'Rest/mirrored ZZZ regressed.'
 $f.Dragging=$true;End-FoxDrag | Out-Null;Assert-Refinement ($f.Rest -and $f.Action -eq 'sleep') 'Rest drag regressed.';Wake-Fox
 Assert-Refinement ((@($script:foxMenu.Items | ForEach-Object Header) -join ',') -eq 'Rest,Wake up,Change appearance,Revert to v28,Exit') 'Rollback/appearance menus are incorrect.'
 $script:foxWorldRuntime.SurfaceTest=$null;Reset-FoxTestFloor
 [Console]::WriteLine('PASS: v30 eight-frame lateral walk, rasterized paw support drift <= one logical pixel in six sizes/two headings, literal locked body, opaque pixels, five canonical run coats, original run silhouettes/order, unchanged idle/menu/other poses, Rest and rollback.')
}
