function Test-FoxRuntimeStateInitialization {
 $expectedProperties=@(
  'X','Y','Ground','Facing','Action','Born','Until','Rest','Dragging','SuppressClick','PressAt','Offset','PauseUntil','Jump','TargetX','TailCenter','TailGround','ScreenSignature','Poses','HeartAt','NextHeart','NextScreen','LastTime',
  'Stride','TravelSpeed','Speed','Velocity','LastPose','NextSpeed','NextCursor','CursorVisit','Support','Route','Moving','LastMotion','SupportPoll','WakeFrom','WalkPhaseV30',
  'WalkMode','WalkStopPhase','WalkStopX','WalkAfter','WalkHoldUntil','WalkSavedTarget','WalkEntryPhase','WalkEntryUntil','WalkBlockedAt','WalkLand','WalkDisplayX','WalkRenderedPose',
  'Grounded','FlightPhase','VerticalVelocity','PendingAction','PendingAppearance','LandingUntil','PreviousAction','DragPressPointer','MotionCorrections',
  'NextRoar','RoarNextNote','RoarLastNote','RoarFrame'
 )
 $savedFox=$script:fox;$savedRandom=$script:desktopContext.Random;$savedSupports=@($script:foxWorldRuntime.Supports);$savedSurfaceTest=$script:foxWorldRuntime.SurfaceTest
 try {
  $worldProperties=@($script:foxWorldRuntime.PSObject.Properties.Name | Sort-Object) -join ','
  Assert-Refinement ($worldProperties -eq 'Supports,SurfaceTest' -and $script:foxWorldRuntime.Supports -is [array] -and $script:foxWorldRuntime.Supports.Count -eq 0 -and $null -eq $script:foxWorldRuntime.SurfaceTest) 'Fox world runtime defaults changed.'
  $seed=4817;$expectedFactoryRandom=[System.Random]::new($seed);$expectedFactoryFirst=$expectedFactoryRandom.Next()
  $probeRandom=[System.Random]::new($seed);$script:desktopContext.Random=$probeRandom
  $state=New-FoxRuntimeState
  $actualNames=@($state.PSObject.Properties.Name | Sort-Object) -join ',';$expectedNames=@($expectedProperties | Sort-Object) -join ','
  Assert-Refinement ($actualNames -eq $expectedNames) 'Fox runtime state schema is incomplete or has duplicate properties.'
  Assert-Refinement ($state.Offset -is [Windows.Point] -and $state.DragPressPointer -eq $null) 'Fox pointer state defaults changed.'
  Assert-Refinement ($state.Speed -eq 90.0 -and $state.WalkMode -eq 'travel' -and $state.WalkLand -eq 0.0) 'Fox movement defaults changed.'
  Assert-Refinement ($state.Grounded -eq $true -and $state.FlightPhase -eq 'grounded' -and $state.PreviousAction -eq 'idle') 'Fox physics defaults changed.'
  Assert-Refinement ($state.NextCursor -eq 20000.0 -and $state.RoarLastNote -eq -1 -and $state.RoarFrame -eq 0) 'Fox activity defaults changed.'
  Assert-Refinement ($state.Rest -is [bool] -and $state.Dragging -is [bool] -and $state.Grounded -is [bool] -and $state.Speed -is [double] -and $state.MotionCorrections -is [int]) 'Fox runtime state property types changed.'
  $afterFactory=$probeRandom.Next();Assert-Refinement ($afterFactory -eq $expectedFactoryFirst) 'Fox state factory consumed a random value.'

  $expectedInitializerRandom=[System.Random]::new($seed);$expectedCursor=$expectedInitializerRandom.Next(15000);$expectedAfter=$expectedInitializerRandom.Next()
  $script:desktopContext.Random=[System.Random]::new($seed);$script:fox=New-FoxRuntimeState;$script:foxWorldRuntime.Supports=@([pscustomobject]@{Kind='fixture'});$script:foxWorldRuntime.SurfaceTest=@()
  Initialize-FoxAutonomy
  $afterInitializer=$script:desktopContext.Random.Next()
  Assert-Refinement ($script:fox.NextCursor -eq 20000+$expectedCursor -and $afterInitializer -eq $expectedAfter) 'Fox initializer changed its random draw count or NextCursor schedule.'
  Assert-Refinement ($script:foxWorldRuntime.Supports.Count -eq 0 -and $null -eq $script:foxWorldRuntime.SurfaceTest) 'Fox world runtime initialization did not clear support state and test override.'
  Assert-Refinement ($script:fox.WalkMode -eq 'travel' -and $script:fox.WalkLand -eq 0.0 -and $script:fox.Grounded -and $script:fox.FlightPhase -eq 'grounded' -and $script:fox.RoarLastNote -eq -1) 'Fox initializer changed consolidated defaults.'
  [Console]::WriteLine('PASS: complete Fox state schema, defaults, types and initializer random order.')
 } finally {
  $script:fox=$savedFox;$script:desktopContext.Random=$savedRandom;$script:foxWorldRuntime.Supports=$savedSupports;$script:foxWorldRuntime.SurfaceTest=$savedSurfaceTest
 }
}
