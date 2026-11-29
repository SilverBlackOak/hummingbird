function Test-FoxBehaviorCommands {
 $expectedRandom=[System.Random]::new(9187);$actualRandom=[System.Random]::new(9187)
 foreach($roll in 0..99){
  $choice=Get-FoxBehaviorChoice $roll;$action='idle';$seconds=2.0
  switch($choice){
   'idle-long'{$seconds=2+$expectedRandom.Next(4)}
   'roar'{$action='roar';$seconds=0.0}
   'run'{$action='run';$seconds=3+$expectedRandom.Next(4)}
   'jump'{$action='jump';$seconds=$null}
   'sleep'{$action='sleep';$seconds=12.0}
  }
  $command=New-FoxBehaviorCommand $choice 100.0 100.0 $actualRandom
  Assert-Refinement ($command.Action -eq $action -and $command.Seconds -eq $seconds) ('Fox behavior command changed at roll '+$roll)
 }
 Assert-Refinement ($actualRandom.Next() -eq $expectedRandom.Next()) 'Fox behavior command generation changed the random draw count.'

 $before=New-FoxBehaviorCommand 'roar' 99.0 100.0 ([System.Random]::new(1))
 $equal=New-FoxBehaviorCommand 'roar' 100.0 100.0 ([System.Random]::new(1))
 $after=New-FoxBehaviorCommand 'roar' 101.0 100.0 ([System.Random]::new(1))
 Assert-Refinement ($before.Action -eq 'idle' -and $before.Seconds -eq 2.0) 'Fox roar cooldown before its deadline changed.'
 Assert-Refinement ($equal.Action -eq 'roar' -and $after.Action -eq 'roar') 'Fox roar cooldown deadline boundary changed.'
 [Console]::WriteLine('PASS: 100 Fox action commands, durations, random draw count and roar cooldown boundaries.')
}
