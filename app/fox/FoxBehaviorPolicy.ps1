# Choose autonomous fox activities separately from movement and frame updates.
function Get-FoxBehaviorChoice([int]$roll) {
 if($roll -lt 0 -or $roll -gt 99){throw 'Fox behavior roll must be from 0 through 99.'}
 if($roll -lt 36){return 'idle-long'}
 if($roll -lt 48){return 'roar'}
 if($roll -lt 67){return 'run'}
 if($roll -lt 80){return 'jump'}
 if($roll -lt 87){return 'idle-short'}
 if($roll -lt 93){return 'sleep'}
 return 'idle-short'
}

function Choose-FoxActivity {
 $choice=Get-FoxBehaviorChoice ($script:desktopContext.Random.Next(100));$now=$script:desktopContext.Clock.Elapsed.TotalMilliseconds
 switch($choice){
  'idle-long'{Set-FoxAction 'idle' (2+$script:desktopContext.Random.Next(4))}
  'roar'{if($now -ge $script:fox.NextRoar){Set-FoxAction 'roar'}else{Set-FoxAction 'idle' 2}}
  'run'{Set-FoxAction 'run' (3+$script:desktopContext.Random.Next(4))}
  'jump'{Start-FoxJump}
  'sleep'{Set-FoxAction 'sleep' 12}
  default{Set-FoxAction 'idle' 2}
 }
}
