function Test-BirdBehaviorPolicy {
 $now=Get-Date;$due=$now.AddSeconds(-10)
 $names=@('nextPlay','nextNatureVisit','nextCursorVisit','nextWaterfall','nextSpider','nextNap')
 $saved=@{};foreach($name in $names){$saved[$name]=Get-Variable -Name $name -Scope Script -ValueOnly}
 $savedItemDrag=$script:itemDrag
 try {
  foreach($name in $names){Set-Variable -Name $name -Scope Script -Value $due}
  $script:itemDrag=$false
  Update-BirdBehaviorPolicy $now $true 0 0
  foreach($name in $names){Assert-Refinement ((Get-Variable -Name $name -Scope Script -ValueOnly) -eq $due) ('Locked bird behavior changed '+$name)}
  [Console]::WriteLine('PASS: locked bird state suppresses every autonomous behavior schedule.')
 } finally {
  foreach($name in $names){Set-Variable -Name $name -Scope Script -Value $saved[$name]}
  $script:itemDrag=$savedItemDrag
 }
}
