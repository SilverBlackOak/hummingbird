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
  }elseif($step -eq 20){$f.TargetX=(Get-FoxBounds).Left}
  if($step -gt 1 -and $f.Action -eq 'walk' -and $f.Moving){
   $script:foxV30NativeTravel+=[Math]::Abs($f.X-$script:foxV30NativeX);$script:foxV30NativeX=$f.X
   $scale=$script:foxImage.Width/128
   foreach($leg in 0..3){
    $p=[FoxWalkV33]::Paw($leg,$f.WalkPhaseV30);$contact=[Math]::Floor($f.WalkPhaseV30-$leg*.25)
    if($p[2] -eq 1){
     $actual=[FoxWalkV33]::ActualPaw($script:foxV33Models[$script:companionSettings.Palette],$leg,$f.WalkPhaseV30)
     $world=$f.X+$(if($f.Facing -gt 0){$actual[0]*$scale}else{$script:foxImage.Width-$actual[0]*$scale})
     $previous=$script:foxV30Contacts[$leg]
     if($previous -and $previous.Cycle -eq $contact -and $previous.Facing -eq $f.Facing){Assert-Refinement ([Math]::Abs($world-$previous.X) -le $scale+.0001) 'Live support paw slid while its contact was held.'}
     else{$script:foxV30Contacts[$leg]=[pscustomobject]@{Cycle=$contact;Facing=$f.Facing;X=$world}}
    }else{$script:foxV30Contacts.Remove($leg)}
   }
  }
  if($step -in @(5,15,25,35)){Save-FoxDetailPreview $script:foxWindow ('DesktopCompanions_v33-live-walk-'+$step)}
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
  $frames=Get-FoxFrames $coat;$base=& $script:foxV33Base $coat;$model=$script:foxV33Models[$coat]
  foreach($key in $base.Keys){if($key -ne 'walk'){foreach($i in 0..($base[$key].Count-1)){Assert-Refinement ([object]::ReferenceEquals($frames[$key][$i],$base[$key][$i])) ('Non-walk state changed: '+$key)}}}
  Assert-Refinement ($frames.walk.Count -eq 8) 'The walk sheet must contain eight chronological poses.'
  $original=& $script:foxV30Base $coat;$palette=(Get-FoxCycleBytes $original.idle[0])+(Get-FoxCycleBytes $original.walk[1])
  foreach($i in 0..127){
   $phase=$i/128.0;$bytes=[FoxWalkV33]::Walk($model,$phase)
   Assert-Refinement ([FoxWalkV33]::Opaque($bytes)) 'Walk contains partial alpha.'
   Assert-Refinement ([FoxWalkV33]::InPalette($bytes,$palette)) 'Walk introduced a new color.'
   Assert-Refinement ([FoxWalkV33]::Components($bytes) -eq 1) ('Walk has a detached body part: '+$coat+' phase '+$phase)
   foreach($leg in 0..3){
    $j=[FoxWalkV33]::Joints($leg,$phase)
    $limb=[FoxWalkV33]::IsolatedLimb($model,$leg,$phase)
    Assert-Refinement ([FoxWalkV33]::Components($limb) -eq 1) ('Fragmented isolated limb '+$leg+' phase '+$phase)
    $upper=[Math]::Sqrt([Math]::Pow($j[0]-$j[9],2)+[Math]::Pow($j[1]-$j[10],2))
    $lower=[Math]::Sqrt([Math]::Pow($j[6]-$j[0],2)+[Math]::Pow($j[7]-$j[1],2))
    $ankle=[Math]::Sqrt([Math]::Pow($j[2]-$j[6],2)+[Math]::Pow($j[3]-$j[7],2))
    Assert-Refinement ([Math]::Abs($upper-$j[4]) -lt .00001 -and [Math]::Abs($lower-$j[5]) -lt .00001 -and [Math]::Abs($ankle-$j[8]) -lt .00001) 'Walking limb length changed.'
   }
  }
  foreach($leg in 0..3){
   $first=$null
   foreach($i in 0..60){
    $phase=$leg*.25+[FoxWalkV33]::Duty*$i/61
    $paw=[FoxWalkV33]::ActualPaw($model,$leg,$phase)
    $world=$phase*[FoxWalkV33]::Stride+$paw[0]
    if($null -eq $first){$first=$world}
    Assert-Refinement ([Math]::Abs($world-$first) -le 1.00001) 'Rendered support paw slides.'
    Assert-Refinement ($paw[1] -eq 82) 'Support paw leaves the ground.'
   }
  }
 }
 foreach($leg in 0..3){
  $t=$leg*.25;$p=[FoxWalkV33]::Paw($leg,$t)
  Assert-Refinement ($p[2] -eq 1) 'Four-beat contact order is incorrect.'
  $before=[FoxWalkV33]::Paw($leg,($t+[FoxWalkV33]::Duty-.00001));$after=[FoxWalkV33]::Paw($leg,($t+[FoxWalkV33]::Duty+.00001))
  Assert-Refinement ([Math]::Abs($before[0]-$after[0]) -lt .001) 'Toe-off position jumps.'
 }
 $front=[FoxWalkV33]::Paw(1,(.25+.45));$shoulder=[FoxWalkV33]::Anchor(80,60,(.25+.45))
 Assert-Refinement ([Math]::Abs($front[0]-$shoulder[0]) -lt 1) 'The front paw never passes underneath its shoulder.'
 Assert-Refinement ([Math]::Abs([FoxWalkV33]::JointPose($true,.82)-[FoxWalkV33]::JointPose($false,.82)) -gt .5) 'Front wrist and hind hock use the same motion.'
 Set-FoxAppearance 1 'Orange' 'Crystal';Reset-FoxTestFloor
 $hip0=[FoxWalkV33]::BodyOffset(53,0);$hip1=[FoxWalkV33]::BodyOffset(53,.25)
 Assert-Refinement ([Math]::Abs($hip0-$hip1) -gt 1) 'Walking hips have no visible load response.'
 Assert-Refinement ([Math]::Abs([FoxWalkV33]::BodyOffset(53,0)-[FoxWalkV33]::BodyOffset(80,0)) -gt .3) 'Shoulder and hip move as one rigid block.'
 Assert-Refinement ([FoxWalkV33]::BodyOffset(100,0) -eq [FoxWalkV33]::BodyOffset(100,.25)) 'Walking head follows the full torso bob.'
 [Console]::WriteLine('PASS: walk-only identity for all other states, five palettes, individually connected limb surfaces, original segment lengths, opaque whole fox, rendered paw contacts, visible offset hip/shoulder load and steady head.')
}




