$script:foxV48Core=${function:Test-FoxCore}
function Test-FoxCore {
 & $script:foxV48Core
 $expected=@(foreach($roll in 0..99){
  if($roll -lt 36){'idle-long'}
  elseif($roll -lt 48){'roar'}
  elseif($roll -lt 67){'run'}
  elseif($roll -lt 80){'jump'}
  elseif($roll -lt 87){'idle-short'}
  elseif($roll -lt 93){'sleep'}
  else{'idle-short'}
 })
 foreach($roll in 0..99){Assert-Refinement ((Get-FoxBehaviorChoice $roll) -eq $expected[$roll]) ('Fox behavior choice changed at roll '+$roll)}
 Assert-Refinement ((@($expected | Where-Object {$_ -eq 'idle-long'}).Count) -eq 36) 'Long-idle choice weight changed.'
 Assert-Refinement ((@($expected | Where-Object {$_ -eq 'roar'}).Count) -eq 12) 'Roar choice weight changed.'
 Assert-Refinement ((@($expected | Where-Object {$_ -eq 'run'}).Count) -eq 19) 'Run choice weight changed.'
 Assert-Refinement ((@($expected | Where-Object {$_ -eq 'jump'}).Count) -eq 13) 'Jump choice weight changed.'
 Assert-Refinement ((@($expected | Where-Object {$_ -eq 'idle-short'}).Count) -eq 14) 'Short-idle choice weight changed.'
 Assert-Refinement ((@($expected | Where-Object {$_ -eq 'sleep'}).Count) -eq 6) 'Sleep choice weight changed.'
 foreach($invalid in @(-1,100)){try{Get-FoxBehaviorChoice $invalid;throw 'Invalid fox behavior roll was accepted.'}catch{if($_.Exception.Message -eq 'Invalid fox behavior roll was accepted.'){throw}}}
 foreach($coat in @('Silver','Ivory','Orange','Crimson','Teal')){
  Set-FoxAppearance 1 $coat 'Crystal';Reset-FoxTestFloor;$f=$script:fox;$f.Grounded=$true;$f.Facing=1;Clear-FoxRoarNotes
  Set-FoxAction 'roar';$born=$f.Born;$x=$f.X;$y=$f.Y
  Update-FoxMotion ($born+1541) .016 0 0;Update-FoxPose ($born+1541)
  Assert-Refinement ($f.Action -eq 'roar_return' -and $f.RoarFrame -eq 11) 'Roar skipped its explicit closing stage.'
  $returnBorn=$f.Born
  Update-FoxMotion ($returnBorn+180) .016 0 0;Update-FoxPose ($returnBorn+180)
  Assert-Refinement ($f.RoarFrame -eq 12 -and $f.Action -eq 'roar_return') 'Head-lowering pose was skipped.'
  Update-FoxMotion ($returnBorn+340) .016 0 0;Update-FoxPose ($returnBorn+340)
  Assert-Refinement ($f.LastPose -eq $f.Poses.idle[0] -and $f.Action -eq 'roar_return') 'Recovery did not reach the exact default sprite.'
  Update-FoxMotion ($returnBorn+500) .016 0 0;Update-FoxPose ($returnBorn+500)
  Assert-Refinement ($f.Action -eq 'idle' -and $f.LastPose -eq $f.Poses.idle[0]) 'Roar did not settle into default idle.'
  Update-FoxMotion ($returnBorn+1000) .016 0 0;Update-FoxPose ($returnBorn+1000)
  Assert-Refinement ($f.Action -eq 'idle' -and $f.LastPose -eq $f.Poses.idle[0] -and $f.X -eq $x -and $f.Y -eq $y -and $script:foxRoarRuntime.Notes.Count -eq 0) 'Default hold moved, changed art, or emitted new notes.'
 }
 Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v48-return-default'
 Reset-FoxTestFloor
 [Console]::WriteLine('PASS: five-coat chronological mouth close/head lower/default recovery, exact default bitmap, 1.2-second idle hold, stable root and no recovery emissions.')
}
