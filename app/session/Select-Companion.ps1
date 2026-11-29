$script:paletteFrames = @{}
@('Ruby-throated',"Anna's",'Rufous','Violet-crowned','Black-chinned') | ForEach-Object { $script:paletteFrames[$_] = Get-BirdFrames $_ }
$script:desktopContext.Clock = [Diagnostics.Stopwatch]::StartNew()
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
$script:companionSettings.PetName = if ([string]::IsNullOrWhiteSpace($nameBox.Text)) { 'Pip' } else { $nameBox.Text.Trim() }
$script:companionSettings.Palette = [string]$paletteBox.SelectedItem.Tag
$script:companionSettings.SizeIndex=$sizeBox.SelectedIndex
$script:companionSettings.FlightMode=Get-MenuValue $modeBox
$script:companionSettings.BirdStyle=Get-MenuValue $styleBox
$script:companionSettings.PetSize=@(120.8,181.6,241.6)[$script:companionSettings.SizeIndex]
if($SwitchTest -and $ResumeCompanion){
  Assert-Refinement ($setup.Tag.Animal -eq $saved.Animal -and $script:companionSettings.PetName -eq $saved.Name -and $script:companionSettings.SizeIndex -eq $saved.Size -and $script:companionSettings.Palette -eq $saved.Palette -and $script:companionSettings.FlightMode -eq $saved.Mode -and $script:companionSettings.BirdStyle -eq $saved.Style) 'Animal replacement lost confirmed settings.'
  [Console]::WriteLine('PASS: replaced pet restored all confirmed '+$saved.Animal+' settings.')
}


