# Reuse the native v22 appearance/Rest/switch driver, replace its old gait
# assumptions with correction-specific assertions and pixel evidence.
# Use the unchanged native appearance/Rest/animal-switch driver.
function Start-FoxTests {
 $script:foxV30NativeStep=0;$script:foxV30Contacts=@{}
 $script:foxV30NativeTimer=[Windows.Threading.DispatcherTimer]::new();$script:foxV30NativeTimer.Interval=[timespan]::FromMilliseconds(50)
 $script:foxV30NativeTimer.Add_Tick({try{
  $f=$script:fox;$step=$script:foxV30NativeStep
  if($step -eq 0){
   Set-FoxAppearance 1 'Orange' 'Crystal';Reset-FoxTestFloor;Set-FoxAction 'walk' 30;$b=Get-FoxBounds;$f.TargetX=$b.Right-$script:foxImage.Width;$script:foxV30NativeX=$f.X;$script:foxV30NativeTravel=0.0
   $script:foxV34TestFacing=$f.Facing
  }elseif($step -eq 30){$f.TargetX=(Get-FoxBounds).Left}
  if($step -eq 5){
   foreach($item in $script:foxMenu.Items){Assert-Refinement ([string]$item.Header -notmatch 'diagnostic|revert|version') 'A debug or version entry remains in the pet menu.'}
   foreach($item in $script:foxTray.ContextMenuStrip.Items){Assert-Refinement ($item.Text -notmatch 'diagnostic|revert|version') 'A debug or version entry remains in the tray menu.'}
  }
  if($f.Facing -ne $script:foxV34TestFacing){
   Assert-Refinement ($f.Velocity -eq 0 -and -not $f.Moving) 'Facing reversed during a moving stride.'
   $script:foxV34TestFacing=$f.Facing
  }
  if($step -gt 1 -and $f.Action -eq 'walk' -and $f.Moving){
   $script:foxV30NativeTravel+=[Math]::Abs($f.X-$script:foxV30NativeX);$script:foxV30NativeX=$f.X
   $scale=$script:foxImage.Width/128
   foreach($leg in 0..3){
    $p=[FoxWalkV34]::Paw($leg,$f.WalkPhaseV30);$contact=[Math]::Floor($f.WalkPhaseV30-[FoxWalkV34]::ContactPhase($leg))
    if($p[2] -eq 1){
     $actual=[FoxWalkV34]::ActualPawAt($script:foxV34Models[$script:companionSettings.Palette],$leg,$f.WalkPhaseV30,($f.X/$scale),$f.Facing)
     $world=$f.WalkDisplayX+$(if($f.Facing -gt 0){$actual[0]*$scale}else{$script:foxImage.Width-$actual[0]*$scale})
     $previous=$script:foxV30Contacts[$leg]
     if($previous -and $previous.Cycle -eq $contact -and $previous.Facing -eq $f.Facing){Assert-Refinement ([Math]::Abs($world-$previous.X) -lt .00001) 'Live whole-paw pixels slid while their contact was held.'}
     else{$script:foxV30Contacts[$leg]=[pscustomobject]@{Cycle=$contact;Facing=$f.Facing;X=$world}}
    }else{$script:foxV30Contacts.Remove($leg)}
   }
  }
  if($step -in @(5,15,25,35,55)){Save-FoxDetailPreview $script:foxWindow ('DesktopCompanions_v39-live-walk-'+$step)}
  if($step -ge 59){
   Assert-Refinement ($f.WalkPhaseV30 -gt .5 -and $script:foxV30NativeTravel -gt 20) ('Live walk did not advance: phase='+$f.WalkPhaseV30+' distance='+$script:foxV30NativeTravel)
   $script:foxV30NativeTimer.Stop();[Console]::WriteLine('PASS: live native walk in both headings preserves textured ground contacts and produces runtime snapshots.');& $script:foxV30LegacyTests
  }
  $script:foxV30NativeStep++
 }catch{[Console]::Error.WriteLine($_.ToString()+"`n"+$_.ScriptStackTrace);$script:foxV30NativeTimer.Stop();$script:foxWindow.Close();[Environment]::Exit(1)}})
 $script:foxV30NativeTimer.Start()
}

function Test-FoxCore {
 foreach($coat in @('Silver','Ivory','Orange','Crimson','Teal')){
  $frames=Get-FoxFrames $coat;$base=& $script:foxV34Base $coat;$model=$script:foxV34Models[$coat]
  Assert-Refinement (-not $frames.ContainsKey('tail')) 'Removed tail chase remains in active frames.'
  foreach($key in $base.Keys){if($key -notin @('walk','jump','tail')){foreach($i in 0..($base[$key].Count-1)){Assert-Refinement ([object]::ReferenceEquals($frames[$key][$i],$base[$key][$i])) ('Protected state changed: '+$key)}}}
  Assert-Refinement ([object]::ReferenceEquals($frames.jump[0],$base.idle[0]) -and [object]::ReferenceEquals($frames.jump[-1],$base.idle[0])) 'Jump changed its neutral endpoints.'
  foreach($pair in @(@(1,2),@(2,3),@(3,4),@(4,6),@(5,8))){Assert-Refinement ([object]::ReferenceEquals($frames.jump[$pair[0]],$base.run[$pair[1]])) 'Jump does not use approved running anatomy and colors.'}
  Assert-Refinement ($frames.walk.Count -eq 16) 'The walk sheet must contain sixteen chronological poses.'
  $original=& $script:foxV30Base $coat;$palette=(Get-FoxCycleBytes $original.idle[0])+(Get-FoxCycleBytes $original.walk[1])
  $pawShapes=@{}
  foreach($i in 0..127){
   $phase=$i/128.0;$bytes=[FoxWalkV34]::Walk($model,$phase)
   Assert-Refinement ([FoxWalkV34]::Opaque($bytes)) 'Walk contains partial alpha.'
   Assert-Refinement ([FoxWalkV34]::InPalette($bytes,$palette)) 'Walk introduced a new color.'
   Assert-Refinement ([FoxWalkV34]::Components($bytes) -eq 1) ('Walk has a detached body part: '+$coat+' phase '+$phase)
   foreach($leg in 0..3){
    $j=[FoxWalkV34]::Joints($leg,$phase)
    $limb=[FoxWalkV34]::IsolatedLimb($model,$leg,$phase)
    $paw=[FoxWalkV34]::PawSurface($model,$leg,$phase);$shape=[FoxWalkV34]::PawShape($paw)
    if($pawShapes.ContainsKey($leg)){Assert-Refinement ($pawShapes[$leg] -eq $shape) 'The complete paw changed shape or color.'}else{$pawShapes[$leg]=$shape}
    if(([FoxWalkV34]::Paw($leg,$phase))[2] -eq 1){Assert-Refinement ([FoxWalkV34]::VisiblePaw($bytes,$paw) -ge .35) 'A supporting paw vanished behind the other legs.'}
    Assert-Refinement ([FoxWalkV34]::Components($limb) -eq 1) ('Fragmented isolated limb '+$leg+' phase '+$phase)
    $upper=[Math]::Sqrt([Math]::Pow($j[0]-$j[9],2)+[Math]::Pow($j[1]-$j[10],2))
    $lower=[Math]::Sqrt([Math]::Pow($j[6]-$j[0],2)+[Math]::Pow($j[7]-$j[1],2))
    $ankle=[Math]::Sqrt([Math]::Pow($j[2]-$j[6],2)+[Math]::Pow($j[3]-$j[7],2))
    Assert-Refinement ([Math]::Abs($upper-$j[4]) -lt .00001 -and [Math]::Abs($lower-$j[5]) -lt .00001 -and [Math]::Abs($ankle-$j[8]) -lt .00001) 'Walking limb length changed.'
   }
  }
  foreach($leg in 0..3){
   $first=$null
   foreach($i in 0..60){
    $phase=[FoxWalkV34]::ContactPhase($leg)+[FoxWalkV34]::Duty*$i/61
    $paw=[FoxWalkV34]::ActualPaw($model,$leg,$phase)
    $world=$phase*[FoxWalkV34]::Stride+$paw[0]
    if($null -eq $first){$first=$world}
    Assert-Refinement ([Math]::Abs($world-$first) -le 1.00001) 'Rendered support paw slides.'
    Assert-Refinement ($paw[1] -eq 82) 'Support paw leaves the ground.'
   }
  }
 }
 foreach($leg in 0..3){
  $t=[FoxWalkV34]::ContactPhase($leg);$p=[FoxWalkV34]::Paw($leg,$t)
  Assert-Refinement ($p[2] -eq 1) 'Four-beat contact order is incorrect.'
  $before=[FoxWalkV34]::Paw($leg,($t+[FoxWalkV34]::Duty-.00001));$after=[FoxWalkV34]::Paw($leg,($t+[FoxWalkV34]::Duty+.00001))
  Assert-Refinement ([Math]::Abs($before[0]-$after[0]) -lt .001) 'Toe-off position jumps.'
 }
 $front=[FoxWalkV34]::Paw(1,([FoxWalkV34]::ContactPhase(1)+.207));$shoulder=[FoxWalkV34]::Anchor(80,60,([FoxWalkV34]::ContactPhase(1)+.207))
 $shoulder[0]+=[FoxWalkV34]::ForePlacement
 Assert-Refinement ([Math]::Abs($front[0]-$shoulder[0]) -lt 1) 'The front paw never passes underneath its shoulder.'
 Assert-Refinement ([Math]::Abs([FoxWalkV34]::JointPose($true,.82)-[FoxWalkV34]::JointPose($false,.82)) -gt .4) 'Front wrist and hind hock use the same motion.'
 Set-FoxAppearance 1 'Orange' 'Crystal';Reset-FoxTestFloor
 $hip0=[FoxWalkV34]::BodyOffset(53,0);$hip1=[FoxWalkV34]::BodyOffset(53,.25)
 Assert-Refinement ([Math]::Abs($hip0-$hip1) -gt 1.1 -and [Math]::Abs($hip0-$hip1) -lt 1.3) 'Walking hips have no visible restrained load response.'
 Assert-Refinement ([Math]::Abs([FoxWalkV34]::BodyOffset(53,0)-[FoxWalkV34]::BodyOffset(80,0)) -gt .3) 'Shoulder and hip move as one rigid block.'
 Assert-Refinement ([FoxWalkV34]::BodyOffset(100,0) -eq [FoxWalkV34]::BodyOffset(100,.25)) 'Walking head follows the full torso bob.'
 Set-FoxAction 'tail' 4;Assert-Refinement ($script:fox.Action -ne 'tail') 'Removed tail chase can still start.'
 [Console]::WriteLine('PASS: protected run/idle/sleep identity, approved run-based jump frames, five palettes, connected fixed-length walking limbs, opaque whole fox, planted paw pixels, restrained offset hip/shoulder load and steady head.')
}






