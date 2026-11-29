$script:foxV47Core=${function:Test-FoxCore}
function Test-FoxRoarRuntimeDefaults {
 $runtime=$script:foxRoarRuntime;$expectedRuntimeProperties=@('Frames','Mouth','NoteSprites','Notes') | Sort-Object
 $actualRuntimeProperties=@($runtime.PSObject.Properties.Name | Sort-Object) -join ',';$expectedRuntimeProperties=$expectedRuntimeProperties -join ','
 Assert-Refinement ($actualRuntimeProperties -eq $expectedRuntimeProperties -and $runtime.Frames -is [hashtable] -and $runtime.Frames.Count -eq 0 -and $runtime.Mouth.Count -eq 0 -and $null -eq $runtime.NoteSprites -and $runtime.Notes -is [Collections.Generic.List[object]] -and $runtime.Notes.Count -eq 0) 'Fox roar runtime subsystem defaults changed.'
}
function Test-FoxCore {
 & $script:foxV47Core
 foreach($coat in @('Silver','Ivory','Orange','Crimson','Teal')){
  $frames=Get-FoxRoarFrames $coat;$master=Get-FoxCycleBytes (Get-FoxFrames $coat).idle[0]
  Assert-Refinement ($frames.Count -eq 14 -and $frames[0] -eq (Get-FoxFrames $coat).idle[0] -and $frames[-1] -eq $frames[0]) 'Roar has missing frames or mismatched neutral endpoints.'
  foreach($frame in $frames){$p=Get-FoxCycleBytes $frame;Assert-Refinement ([FoxWalkV34]::Opaque($p) -and [FoxWalkV34]::InPalette($p,$master) -and [FoxWalkV34]::Components($p) -eq 1) 'Roar has alpha, palette, or connectivity defects.'}
 }
 Assert-Refinement ((Get-FoxNoteSprites).Count -eq 6 -and $script:foxRoarRuntime.NoteSprites.Count -eq 6) 'Note symbols missing.'
 Set-FoxAppearance 1 'Silver' 'Crystal';Reset-FoxTestFloor;$f=$script:fox;$f.Grounded=$true;$f.Facing=1;Clear-FoxRoarNotes
 $savedAction=$f.Action;$savedGrounded=$f.Grounded;$savedJump=$f.Jump;$savedDragging=$f.Dragging;$savedLastNote=$f.RoarLastNote;$savedRandom=$script:desktopContext.Random;$childCount=$script:foxCanvas.Children.Count
 try{$f.Action='roar';$f.Jump=$null;$f.Dragging=$false;$script:desktopContext.Random=[Random]::new(47);Emit-FoxRoarNote 7 0
  Assert-Refinement ($script:foxRoarRuntime.Notes.Count -eq 1 -and $script:foxCanvas.Children.Count -eq $childCount+1) ('Fox roar note was not attached to its canvas: notes='+$script:foxRoarRuntime.Notes.Count+' children='+$script:foxCanvas.Children.Count+' expected='+($childCount+1))
  Clear-FoxRoarNotes
  Assert-Refinement ($script:foxRoarRuntime.Notes.Count -eq 0 -and $script:foxCanvas.Children.Count -eq $childCount) 'Fox roar cleanup left a note or canvas image.'
 }finally{$script:desktopContext.Random=$savedRandom;$f.Action=$savedAction;$f.Grounded=$savedGrounded;$f.Jump=$savedJump;$f.Dragging=$savedDragging;$f.RoarLastNote=$savedLastNote;Clear-FoxRoarNotes}
 Set-FoxAction 'roar';$born=$f.Born;$x=$f.X;$y=$f.Y
 Update-FoxPose ($born+600)
 Assert-Refinement ($script:foxRoarRuntime.Notes.Count -eq 0) 'Closed mouth emitted a note.'
 Update-FoxPose ($born+710)
 Assert-Refinement ($script:foxRoarRuntime.Notes.Count -eq 1) 'Open mouth did not emit the first note.'
 $n=$script:foxRoarRuntime.Notes[0];$startY=[Windows.Controls.Canvas]::GetTop($n.Image);$scale=$script:foxImage.Width/256
 Assert-Refinement ([Math]::Abs($n.MouthX-($x+$script:foxRoarRuntime.Mouth[5][0]*$scale)) -lt .001 -and [Math]::Abs($n.MouthY-($y+$script:foxRoarRuntime.Mouth[5][1]*$scale)) -lt .001) 'Note did not originate at the mouth.'
 Update-FoxPose ($born+1100)
 Assert-Refinement ($script:foxRoarRuntime.Notes.Count -eq 2 -and $script:foxRoarRuntime.Notes[1].Symbol -ne $n.Symbol) 'Notes are not emitted sequentially with randomized symbols.'
 Assert-Refinement ([Windows.Controls.Canvas]::GetTop($n.Image) -lt $startY -and $n.Image.Opacity -gt 0 -and $n.Image.Opacity -lt 1) ('Note does not float and fade: startY='+$startY+' y='+[Windows.Controls.Canvas]::GetTop($n.Image)+' opacity='+$n.Image.Opacity+' born='+$n.Born+' now='+($born+1100))
 Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v47-roar-notes'
 $last=$script:foxRoarRuntime.Notes[-1].Born;Update-FoxPose ($born+1600)
 Assert-Refinement ($script:foxRoarRuntime.Notes[-1].Born -eq $last) 'Closing mouth emitted another note.'
 $f.Facing=-1;Emit-FoxRoarNote 7 ($born+1650);$leftNote=$script:foxRoarRuntime.Notes[-1]
 Assert-Refinement ([Math]::Abs($leftNote.MouthX-($x+$script:foxImage.Width-$script:foxRoarRuntime.Mouth[7][0]*$scale)) -lt .001 -and $leftNote.Facing -eq -1) 'Left-facing note is not anchored to the mirrored mouth.'
 Update-FoxRoarNotes ($born+5000);Assert-Refinement ($script:foxRoarRuntime.Notes.Count -eq 0) 'Expired particles remain in the canvas.'
 Assert-Refinement ($f.X -eq $x -and $f.Y -eq $y) 'Roar shifted the physical root.'
 $f.PauseUntil=$born+3000;Update-FoxPose ($born+800);Assert-Refinement ($script:foxRoarRuntime.Notes.Count -eq 0) 'Paused roar emitted notes.';$f.PauseUntil=0
 Set-FoxAction 'idle' 2;Assert-Refinement ($f.LastPose -eq $f.Poses.idle[0]) 'Roar completion retained a raised/open-mouth pose.'
 Reset-FoxTestFloor;Start-FoxJump ($f.X+20) $f.Ground;Set-FoxAction 'roar'
 Assert-Refinement ($f.Jump -and $f.Action -eq 'jump' -and $f.PendingAction.Action -eq 'roar') 'Roar interrupted airborne motion.'
 Emit-FoxRoarNote 7 ($born+6000);Assert-Refinement ($script:foxRoarRuntime.Notes.Count -eq 0) 'Airborne fox emitted a roar note.'
 $f.Jump=$null;$f.FlightPhase='grounded';$f.PendingAction=$null;Reset-FoxTestFloor
 $savedRandom=$script:desktopContext.Random;$script:desktopContext.Random=[Random]::new(47);$selected=$false
 foreach($i in 0..99){Reset-FoxTestFloor;$f.NextRoar=0;Choose-FoxActivity;if($f.Action -eq 'roar'){$selected=$true;break}}
 $script:desktopContext.Random=$savedRandom;Assert-Refinement $selected 'Roar cannot be randomly selected.'
 $f.Jump=$null;$f.FlightPhase='grounded';$f.PendingAction=$null;Reset-FoxTestFloor;Clear-FoxRoarNotes
 [Console]::WriteLine('PASS: fourteen reference roar frames in five locked palettes; six note symbols; mouth-open emission, sequential random selection, mouth anchoring in both headings, float/fade/expiry, fixed root, pause suppression, airborne queueing and random activity selection.')
}
