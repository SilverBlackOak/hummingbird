$script:paletteFrames = @{}
@('Ruby-throated',"Anna's",'Rufous','Violet-crowned','Black-chinned') | ForEach-Object { $script:paletteFrames[$_] = Get-BirdFrames $_ }
$script:animationClock = [Diagnostics.Stopwatch]::StartNew()
$setup=New-AnimalMenu $true 'Pip' $(if($SmokeTest){$TestSize}else{0}) 'Ruby-throated' 'Active' 'Crystal'
if($FoxTest){Set-MenuAnimal $setup.Tag 'Fox'}
if($ResumeCompanion){
  $saved=Get-Content -LiteralPath (Join-Path $script:root 'next-companion.json') -Raw | ConvertFrom-Json
  Set-MenuAnimal $setup.Tag $saved.Animal;$setup.Tag.Name.Text=$saved.Name;$setup.Tag.Size.SelectedIndex=$saved.Size
  foreach($item in $setup.Tag.Palettes.Items){if($item.Tag -eq $saved.Palette){$setup.Tag.Palettes.SelectedItem=$item}}
  $setup.Tag.Mode.SelectedIndex=if($saved.Mode -eq 'Active'){0}else{1};$setup.Tag.Style.SelectedIndex=if($saved.Style -eq 'Crystal'){0}else{1}
}
$nameBox=$setup.Tag.Name;$paletteBox=$setup.Tag.Palettes;$sizeBox=$setup.Tag.Size;$modeBox=$setup.Tag.Mode;$styleBox=$setup.Tag.Style;$startButton=$setup.Tag.Apply
$startButton.Add_Click({param($sender,$eventArgs)[Windows.Window]::GetWindow($sender).DialogResult=$true})
if ($SmokeTest) {
  $setup.Show(); $setup.UpdateLayout()
  Save-AnimalMenuPreview $setup 'DesktopCompanions_v12-start-menu';$setup.Close()
}
if (-not $SmokeTest -and -not $ResumeCompanion) { if (-not $setup.ShowDialog()) { $script:selectionCancelled = $true; return } }
$script:petName = if ([string]::IsNullOrWhiteSpace($nameBox.Text)) { 'Pip' } else { $nameBox.Text.Trim() }
$script:palette = [string]$paletteBox.SelectedItem.Tag
$script:sizeIndex=$sizeBox.SelectedIndex
$script:flightMode=Get-MenuValue $modeBox
$script:birdStyle=Get-MenuValue $styleBox
$script:petSize=@(120.8,181.6,241.6)[$script:sizeIndex]
if($SwitchTest -and $ResumeCompanion){
  Assert-Refinement ($setup.Tag.Animal -eq $saved.Animal -and $script:petName -eq $saved.Name -and $script:sizeIndex -eq $saved.Size -and $script:palette -eq $saved.Palette -and $script:flightMode -eq $saved.Mode -and $script:birdStyle -eq $saved.Style) 'Animal replacement lost confirmed settings.'
  [Console]::WriteLine('PASS: replaced pet restored all confirmed '+$saved.Animal+' settings.')
}


