function Set-MenuAnimal($choices,[string]$animal){
 if($choices.Updating){return};$choices.Updating=$true
 try{
  if($choices.Animal -eq 'Fox'){$choices.FoxPalette=Get-MenuValue $choices.Palettes}else{$choices.BirdPalette=Get-MenuValue $choices.Palettes}
  $choices.Animal=$animal;$names=if($animal -eq 'Fox'){@('Silver','Ivory','Orange','Crimson','Teal')}else{@('Ruby-throated',"Anna's",'Rufous','Violet-crowned','Black-chinned')}
  $selected=if($animal -eq 'Fox'){$choices.FoxPalette}else{$choices.BirdPalette};$choices.Palettes.SelectedIndex=-1
  for($n=0;$n -lt 5;$n++){$item=$choices.Palettes.Items[$n];$item.Tag=$names[$n];$item.ToolTip=$names[$n];$item.Content.Children[1].Text=$names[$n];[Windows.Automation.AutomationProperties]::SetName($item,$names[$n])}
  $choices.Palettes.SelectedIndex=[Math]::Max(0,[Array]::IndexOf($names,$selected))
  $choices.Header.Text='CUSTOMIZE YOUR '+$animal.ToUpper()
  $choices.BirdCard.BorderBrush=Get-RetroBrush $(if($animal -eq 'Hummingbird'){'#00A1AC'}else{'#FFFFFF'})
  $choices.FoxCard.BorderBrush=Get-RetroBrush $(if($animal -eq 'Fox'){'#00A1AC'}else{'#FFFFFF'})
  $choices.BirdCard.Background=Get-RetroBrush $(if($animal -eq 'Hummingbird'){'#D9EFEB'}else{'#F6E9D3'})
  $choices.FoxCard.Background=Get-RetroBrush $(if($animal -eq 'Fox'){'#D9EFEB'}else{'#F6E9D3'})
  $choices.BirdCard.Child.Children[2].Text=if($animal -eq 'Hummingbird'){'SELECTED'}else{'CHOOSE BIRD'}
  $choices.FoxCard.Child.Children[2].Text=if($animal -eq 'Fox'){'SELECTED'}else{'CHOOSE FOX'}
  $choices.Mode.Items[0].Content.Children[2].Text=if($animal -eq 'Fox'){'Explore across windows'}else{'Fly over all windows'}
  $choices.Mode.Items[1].Content.Children[2].Text='Avoid the active window'
 }finally{$choices.Updating=$false}
 Update-RetroMenuPreviews $choices
}
function Update-FoxMenuPreviews($choices){
 if($choices.Updating){return};$color=Get-MenuValue $choices.Palettes;$style=Get-MenuValue $choices.Style;if(-not $color){return}
 foreach($item in $choices.Palettes.Items){$item.Content.Children[0].Source=Get-MenuFoxImage ([string]$item.Tag) $style}
 $source=Get-MenuFoxImage $color $style;$choices.FoxImage.Source=$source;[Windows.Media.RenderOptions]::SetBitmapScalingMode($choices.FoxImage,'NearestNeighbor')
 foreach($selector in @($choices.Size,$choices.Mode)){foreach($item in $selector.Items){$item.Content.Children[0].Source=$source}}
 foreach($item in $choices.Style.Items){$item.Content.Children[0].Source=Get-MenuFoxImage $color ([string]$item.Tag)}
 foreach($selector in @($choices.Palettes,$choices.Size,$choices.Mode,$choices.Style)){foreach($item in $selector.Items){[Windows.Media.RenderOptions]::SetBitmapScalingMode($item.Content.Children[0],'NearestNeighbor')}}
 $choices.Summary.Text=(Get-MenuValue $choices.Size)+'  /  '+(Get-MenuValue $choices.Mode)+'  /  '+$style
}
