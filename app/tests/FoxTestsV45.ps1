# Retain P0 interaction coverage and the native run/menu/sleep/switch driver.
$script:foxP0NativeTests=$script:foxV30LegacyTests
function Test-FoxCore {
 foreach($coat in @('Silver','Ivory','Orange','Crimson','Teal')){
  $frames=Get-FoxFrames $coat;$before=& $script:foxV45FramesBase $coat
  Assert-Refinement (-not $frames.ContainsKey('walk') -and -not $frames.ContainsKey('tail')) 'Removed animation is still active.'
  foreach($key in $frames.Keys){foreach($i in 0..($frames[$key].Count-1)){
   Assert-Refinement ([object]::ReferenceEquals($frames[$key][$i],$before[$key][$i])) ('Protected animation changed: '+$key)
  }}
  Assert-Refinement ((Get-MenuFoxImage $coat 'Crystal').Source -eq $frames.idle[0]) 'Menu fox changed.'
 }
 Reset-FoxTestFloor
 Set-FoxAction 'walk' 2
 Assert-Refinement ($script:fox.Action -eq 'idle') 'A direct walking request was accepted.'
 Start-FoxSettle
 Assert-Refinement ($script:fox.Action -eq 'idle') 'Stopping restored walking frames.'
 $script:fox.Action='walk';$script:fox.Moving=$true
 Update-FoxMotion $script:desktopContext.Clock.Elapsed.TotalMilliseconds .016 0 0
 Assert-Refinement ($script:fox.Action -eq 'idle') 'A stale walking state entered its old brake path.'
 foreach($i in 0..999){Choose-FoxActivity;Assert-Refinement ($script:fox.Action -notin @('walk','settle')) 'Random selection restored walking.';$script:fox.Jump=$null;$script:fox.FlightPhase='grounded';$script:fox.Rest=$false;Reset-FoxTestFloor}
 Reset-FoxTestFloor;Start-FoxJump ($script:fox.X+20) $script:fox.Ground
 Set-FoxAction 'walk' 2
 Assert-Refinement ($script:fox.PendingAction.Action -eq 'idle') 'Queued action retained walking.'
 $script:fox.Jump=$null;$script:fox.FlightPhase='grounded';$script:fox.PendingAction=$null;Reset-FoxTestFloor
 [Console]::WriteLine('PASS: walking/tail chase absent from active frames; protected art/menu identity in five coats; direct, random, stopping and queued walking requests cannot restore walking.')
}
