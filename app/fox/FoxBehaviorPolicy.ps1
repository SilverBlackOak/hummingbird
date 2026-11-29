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

function New-FoxBehaviorCommand([string]$choice,[double]$now,[double]$nextRoar,[System.Random]$random) {
 switch($choice){
  'idle-long'{return [pscustomobject]@{Action='idle';Seconds=(2+$random.Next(4))}}
  'roar'{if($now -ge $nextRoar){return [pscustomobject]@{Action='roar';Seconds=0.0}};return [pscustomobject]@{Action='idle';Seconds=2.0}}
  'run'{return [pscustomobject]@{Action='run';Seconds=(3+$random.Next(4))}}
  'jump'{return [pscustomobject]@{Action='jump';Seconds=$null}}
  'sleep'{return [pscustomobject]@{Action='sleep';Seconds=12.0}}
  default{return [pscustomobject]@{Action='idle';Seconds=2.0}}
 }
}

function Invoke-FoxBehaviorCommand($command) {
 if($null -eq $command){throw 'Fox behavior command is required.'}
 if($command.Action -eq 'jump'){Start-FoxJump;return}
 if($command.Action -notin @('idle','roar','run','sleep')){throw ('Unsupported fox behavior action: '+$command.Action)}
 Set-FoxAction ([string]$command.Action) ([double]$command.Seconds)
}

function Choose-FoxActivity {
 $roll=$script:desktopContext.Random.Next(100);$choice=Get-FoxBehaviorChoice $roll;$now=$script:desktopContext.Clock.Elapsed.TotalMilliseconds
 $command=New-FoxBehaviorCommand $choice $now $script:fox.NextRoar $script:desktopContext.Random
 Invoke-FoxBehaviorCommand $command
}
