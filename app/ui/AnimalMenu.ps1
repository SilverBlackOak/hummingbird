# One native, keyboard-accessible chooser serves startup and live customization.
function Get-RetroBrush([string]$color){return [Windows.Media.BrushConverter]::new().ConvertFromString($color)}
function New-RetroText([string]$text,[double]$size=16){
  $label=[Windows.Controls.TextBlock]::new();$label.Text=$text;$label.FontSize=$size;$label.TextWrapping='Wrap';$label.TextAlignment='Center';$label.VerticalAlignment='Center';return $label
}
function Get-MenuValue($selector){if($selector.SelectedItem){return [string]$selector.SelectedItem.Tag};return ''}
function Get-MenuBirdImage([string]$palette,[string]$style='Crystal'){
  $frame=Get-StyledBirdFrame $script:paletteFrames[$palette][0] $style
  return Get-MenuCutout $frame
}
function Get-MenuCutout($frame){
  $bitmap=[Windows.Media.Imaging.FormatConvertedBitmap]::new($frame,[Windows.Media.PixelFormats]::Bgra32,$null,0)
  $w=$bitmap.PixelWidth;$h=$bitmap.PixelHeight;$bytes=New-Object byte[] ($w*$h*4);$bitmap.CopyPixels($bytes,$w*4,0)
  $b=[PetPixels]::VisibleBounds($bytes,$w,$h)
  $crop=[Windows.Media.Imaging.CroppedBitmap]::new($frame,[Windows.Int32Rect]::new($b[0],$b[1],($b[2]-$b[0]+1),($b[3]-$b[1]+1)));$crop.Freeze();return $crop
}
function New-RetroPaper($content,[double]$width){
  $paper=[Windows.Controls.Border]::new();$paper.Width=$width;$paper.MinHeight=710;$paper.Margin=[Windows.Thickness]::new(6)
  $paper.BorderBrush=Get-RetroBrush '#FFF8E8';$paper.BorderThickness=[Windows.Thickness]::new(3);$paper.CornerRadius=[Windows.CornerRadius]::new(8)
  $paper.Background=[Windows.Media.LinearGradientBrush]::new((Get-RetroBrush '#FFF9EC').Color,(Get-RetroBrush '#F1E3CB').Color,90)
  $grid=[Windows.Controls.Grid]::new();$content.Margin=[Windows.Thickness]::new(20);$grid.Children.Add($content) | Out-Null
  foreach($corner in @(@([string][char]0x250c,'Left','Top'),@([string][char]0x2510,'Right','Top'),@([string][char]0x2514,'Left','Bottom'),@([string][char]0x2518,'Right','Bottom'))){
    $mark=New-RetroText $corner[0] 28;$mark.FontFamily=[Windows.Media.FontFamily]::new('Consolas');$mark.Foreground=Get-RetroBrush '#BB8254'
    $mark.HorizontalAlignment=$corner[1];$mark.VerticalAlignment=$corner[2];$mark.Margin=[Windows.Thickness]::new(5);$mark.IsHitTestVisible=$false;$grid.Children.Add($mark) | Out-Null
  }
  $paper.Child=$grid;return $paper
}
function New-RetroSelector([string[]]$values,[object[]]$images,[double[]]$imageWidths,[string]$accent,[double]$height,[string[]]$details=@()){
  $selector=[Windows.Controls.ListBox]::new();$selector.Height=$height;$selector.Background=[Windows.Media.Brushes]::Transparent;$selector.BorderThickness=[Windows.Thickness]::new(0)
  $selector.SetValue([Windows.Controls.ScrollViewer]::HorizontalScrollBarVisibilityProperty,[Windows.Controls.ScrollBarVisibility]::Disabled)
  $selector.SetValue([Windows.Controls.ScrollViewer]::VerticalScrollBarVisibilityProperty,[Windows.Controls.ScrollBarVisibility]::Disabled)
  $selector.ItemsPanel=[Windows.Markup.XamlReader]::Parse('<ItemsPanelTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"><UniformGrid Rows="1" /></ItemsPanelTemplate>')
  $selector.ItemContainerStyle=[Windows.Markup.XamlReader]::Parse(@"
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" TargetType="ListBoxItem">
 <Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="VerticalContentAlignment" Value="Center"/>
 <Setter Property="Margin" Value="3"/><Setter Property="Padding" Value="5"/><Setter Property="BorderThickness" Value="2"/>
 <Setter Property="BorderBrush" Value="#FFFFFF"/><Setter Property="Background" Value="#FAF0DF"/>
 <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem"><Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" Padding="{TemplateBinding Padding}" CornerRadius="5"><ContentPresenter/></Border></ControlTemplate></Setter.Value></Setter>
 <Style.Triggers><Trigger Property="IsSelected" Value="True"><Setter Property="BorderBrush" Value="$accent"/><Setter Property="BorderThickness" Value="3"/><Setter Property="Background" Value="#DEF1EC"/></Trigger>
 <Trigger Property="IsMouseOver" Value="True"><Setter Property="BorderBrush" Value="$accent"/></Trigger>
 <Trigger Property="IsKeyboardFocusWithin" Value="True"><Setter Property="BorderBrush" Value="#173B40"/></Trigger></Style.Triggers>
</Style>
"@)
  for($i=0;$i -lt $values.Count;$i++){
    $item=[Windows.Controls.ListBoxItem]::new();$item.Tag=$values[$i];$item.ToolTip=$values[$i]
    [Windows.Automation.AutomationProperties]::SetName($item,$values[$i])
    $stack=[Windows.Controls.StackPanel]::new()
    $picture=New-PetImage $images[$i] $imageWidths[$i] ([Math]::Min($imageWidths[$i]*.64,$height-60));$picture.Tag='menu-preview';$picture.HorizontalAlignment='Center';$stack.Children.Add($picture) | Out-Null
    $picture.MaxWidth=$imageWidths[$i];$picture.Width=[double]::NaN
    $label=New-RetroText $values[$i] $(if($values.Count -eq 5){13.5}else{16});$label.MinHeight=24;$stack.Children.Add($label) | Out-Null
    if($details.Count -gt $i){$detail=New-RetroText $details[$i] 12;$detail.Foreground=Get-RetroBrush '#615549';$stack.Children.Add($detail) | Out-Null;$item.ToolTip=$details[$i]}
    $item.Content=$stack;$selector.Items.Add($item) | Out-Null
  }
  return $selector
}
function Add-RetroSection($parent,[string]$title,[string]$accent,$selector){
  $bar=[Windows.Controls.Border]::new();$bar.Background=Get-RetroBrush $accent;$bar.Padding=[Windows.Thickness]::new(10,3,10,3);$bar.Margin=[Windows.Thickness]::new(0,8,0,2)
  $label=New-RetroText (([char]0x00b7)+' '+$title) 19;$label.TextAlignment='Left';$label.FontWeight='Bold';$label.FontFamily=[Windows.Media.FontFamily]::new('Consolas');$label.Foreground=[Windows.Media.Brushes]::White;$bar.Child=$label
  $parent.Children.Add($bar) | Out-Null;$parent.Children.Add($selector) | Out-Null
}
function Update-RetroMenuPreviews($choices){
  if($choices.Updating){return}
  if($choices.Animal -eq 'Fox'){Update-FoxMenuPreviews $choices;return}
  $palette=Get-MenuValue $choices.Palettes;$style=Get-MenuValue $choices.Style
  Update-BirdChoicePreviews $choices.Palettes $style
  $source=Get-MenuBirdImage $palette $style;$choices.AnimalBird.Source=$source
  foreach($selector in @($choices.Size,$choices.Mode)){
    foreach($item in $selector.Items){$item.Content.Children[0].Source=$source}
  }
  $choices.Style.Items[0].Content.Children[0].Source=Get-MenuBirdImage $palette 'Crystal'
  $choices.Style.Items[1].Content.Children[0].Source=Get-MenuBirdImage $palette 'Retro Pixel'
  foreach($selector in @($choices.Palettes,$choices.Size,$choices.Mode,$choices.Style)){
    foreach($item in $selector.Items){$scaling=if($selector -eq $choices.Style){if($item.Tag -eq 'Retro Pixel'){'NearestNeighbor'}else{'HighQuality'}}elseif($style -eq 'Retro Pixel'){'NearestNeighbor'}else{'HighQuality'};[Windows.Media.RenderOptions]::SetBitmapScalingMode($item.Content.Children[0],$scaling)}
  }
  $choices.Summary.Text=(Get-MenuValue $choices.Size)+'  /  '+(Get-MenuValue $choices.Mode)+'  /  '+$style
}
function New-AnimalMenu([bool]$startup,[string]$name,[int]$sizeIndex,[string]$palette,[string]$mode,[string]$style,[double]$testWidth=0,[double]$testHeight=0,[string]$animal='Hummingbird'){
  $dialog=[Windows.Window]::new();$dialog.Title='Desktop Companions - '+$(if($startup){'Choose your companion'}else{'Change appearance'});$dialog.WindowStyle='None';$dialog.ResizeMode='NoResize';$dialog.WindowStartupLocation='CenterScreen';$dialog.Topmost=-not $startup
  $birdPalette=if($palette -in @('Silver','Ivory','Orange','Crimson','Teal')){'Ruby-throated'}else{$palette}
  $workArea=[Windows.Forms.Screen]::FromPoint([Windows.Forms.Cursor]::Position).WorkingArea
  $dialog.Width=[Math]::Min(1080.0,$workArea.Width/$script:dpiScale-32);$dialog.Height=[Math]::Min(800.0,$workArea.Height/$script:dpiScale-32)
  if($testWidth -gt 0){$dialog.Width=[Math]::Min($dialog.Width,$testWidth)};if($testHeight -gt 0){$dialog.Height=[Math]::Min($dialog.Height,$testHeight)}
  $dialog.FontFamily=[Windows.Media.FontFamily]::new('Segoe UI');$dialog.FontSize=15.6;$dialog.Foreground=Get-RetroBrush '#172D30'
  $gradient=[Windows.Media.LinearGradientBrush]::new();$gradient.StartPoint=[Windows.Point]::new(0,0);$gradient.EndPoint=[Windows.Point]::new(.2,1)
  $gradient.GradientStops.Add([Windows.Media.GradientStop]::new((Get-RetroBrush '#064A53').Color,0));$gradient.GradientStops.Add([Windows.Media.GradientStop]::new((Get-RetroBrush '#F49457').Color,1));$dialog.Background=$gradient
  $available=$dialog.Width-24;$sideBySide=$available -ge 1040;$leftWidth=if($sideBySide){420.0}else{$available-12};$rightWidth=if($sideBySide){600.0}else{$available-12}
  $panes=[Windows.Controls.WrapPanel]::new();$panes.Width=$available;$panes.Margin=[Windows.Thickness]::new(0,6,0,6)
  $leftPanel=[Windows.Controls.StackPanel]::new();$title=New-RetroText (([char]0x25c7)+'  CHOOSE AN ANIMAL  '+([char]0x25c7)) 23;$title.FontFamily=[Windows.Media.FontFamily]::new('Consolas');$title.Margin=[Windows.Thickness]::new(0,0,0,22);$leftPanel.Children.Add($title) | Out-Null
  $animals=[Windows.Controls.Primitives.UniformGrid]::new();$animals.Columns=2;$animals.Rows=1
  $birdPanel=[Windows.Controls.StackPanel]::new();$animalBird=New-PetImage (Get-MenuBirdImage $birdPalette $style) 170 170;$animalBird.Margin=[Windows.Thickness]::new(0,14,0,12);$birdPanel.Children.Add($animalBird) | Out-Null
  $birdPanel.Children.Add((New-RetroText 'HUMMINGBIRD' 16)) | Out-Null;$selected=New-RetroText 'SELECTED' 12;$selected.Foreground=Get-RetroBrush '#007D87';$selected.Margin=[Windows.Thickness]::new(0,8,0,8);$birdPanel.Children.Add($selected) | Out-Null
  $birdCard=[Windows.Controls.Border]::new();$birdCard.Background=Get-RetroBrush '#D9EFEB';$birdCard.BorderBrush=Get-RetroBrush '#00A1AC';$birdCard.BorderThickness=[Windows.Thickness]::new(3);$birdCard.CornerRadius=[Windows.CornerRadius]::new(5);$birdCard.Margin=[Windows.Thickness]::new(3);$birdCard.Child=$birdPanel;$animals.Children.Add($birdCard) | Out-Null
  $foxPanel=[Windows.Controls.StackPanel]::new();$fox=New-PetImage (Get-MenuFoxImage) 170 170;$fox.Margin=[Windows.Thickness]::new(0,14,0,12);$foxPanel.Children.Add($fox) | Out-Null
  $foxPanel.Children.Add((New-RetroText 'FOX' 16)) | Out-Null;$soon=New-RetroText 'CHOOSE FOX' 12;$soon.Foreground=Get-RetroBrush '#865631';$soon.Margin=[Windows.Thickness]::new(0,8,0,8);$foxPanel.Children.Add($soon) | Out-Null
  $foxCard=[Windows.Controls.Border]::new();$foxCard.Background=Get-RetroBrush '#F6E9D3';$foxCard.BorderBrush=[Windows.Media.Brushes]::White;$foxCard.BorderThickness=[Windows.Thickness]::new(2);$foxCard.CornerRadius=[Windows.CornerRadius]::new(5);$foxCard.Margin=[Windows.Thickness]::new(3);$foxCard.Child=$foxPanel;$foxCard.ToolTip='Choose fox';$animals.Children.Add($foxCard) | Out-Null
  $foxButton=[Windows.Controls.Button]::new();$foxButton.Content=$foxCard;$foxButton.Background=[Windows.Media.Brushes]::Transparent;$foxButton.BorderThickness=[Windows.Thickness]::new(0);$foxButton.Tag='Fox';$animals.Children.Remove($foxCard);$animals.Children.Add($foxButton) | Out-Null
  $birdButton=[Windows.Controls.Button]::new();$birdButton.Content=$birdCard;$birdButton.Background=[Windows.Media.Brushes]::Transparent;$birdButton.BorderThickness=[Windows.Thickness]::new(0);$birdButton.Tag='Hummingbird';$animals.Children.Remove($birdCard);$animals.Children.Insert(0,$birdButton)
  foreach($button in @($birdButton,$foxButton)){$button.Add_Click({param($sender,$eventArgs)$owner=[Windows.Window]::GetWindow($sender);Set-MenuAnimal $owner.Tag ([string]$sender.Tag)})}
  $leftPanel.Children.Add($animals) | Out-Null
  $nameLabel=New-RetroText 'COMPANION NAME' 17;$nameLabel.FontFamily=[Windows.Media.FontFamily]::new('Consolas');$nameLabel.Margin=[Windows.Thickness]::new(0,38,0,8);$leftPanel.Children.Add($nameLabel) | Out-Null
  $nameField=[Windows.Controls.TextBox]::new();$nameField.Text=$name;$nameField.MaxLength=40;$nameField.FontSize=20;$nameField.Padding=[Windows.Thickness]::new(10,7,10,7);$nameField.Background=Get-RetroBrush '#FFF9EC';$nameField.BorderBrush=Get-RetroBrush '#BB8254';$nameField.BorderThickness=[Windows.Thickness]::new(2);[Windows.Automation.AutomationProperties]::SetName($nameField,'Companion name');$leftPanel.Children.Add($nameField) | Out-Null
  $summary=New-RetroText '' 15;$summary.Margin=[Windows.Thickness]::new(0,22,0,12);$leftPanel.Children.Add($summary) | Out-Null
  $hint=New-RetroText 'DESKTOP COMPANIONS. Change your animal and these options anytime from the pet menu or tray: Change appearance.' 15;$hint.Foreground=Get-RetroBrush '#665344';$hint.Margin=[Windows.Thickness]::new(8,22,8,8);$leftPanel.Children.Add($hint) | Out-Null
  $panes.Children.Add((New-RetroPaper $leftPanel $leftWidth)) | Out-Null
  $rightPanel=[Windows.Controls.StackPanel]::new();$heading=[Windows.Controls.Grid]::new();$heading.Margin=[Windows.Thickness]::new(0,0,0,5)
  $header=New-RetroText 'CUSTOMIZE YOUR HUMMINGBIRD' 22;$header.FontFamily=[Windows.Media.FontFamily]::new('Consolas');$header.Margin=[Windows.Thickness]::new(0,0,26,0);$heading.Children.Add($header) | Out-Null
  $close=[Windows.Controls.Button]::new();$close.Content=[string][char]0x00d7;$close.FontSize=26;$close.Width=28;$close.Height=30;$close.Padding=[Windows.Thickness]::new(0);$close.HorizontalAlignment='Right';$close.Background=[Windows.Media.Brushes]::Transparent;$close.BorderThickness=[Windows.Thickness]::new(0);$close.ToolTip='Cancel changes';$close.IsCancel=$true;$close.Add_Click({param($sender,$eventArgs)[Windows.Window]::GetWindow($sender).Close()});$heading.Children.Add($close) | Out-Null;$rightPanel.Children.Add($heading) | Out-Null
  $names=@('Ruby-throated',"Anna's",'Rufous','Violet-crowned','Black-chinned');$sources=@(foreach($p in $names){Get-MenuBirdImage $p $style})
  $palettes=New-RetroSelector $names $sources @(90,90,90,90,90) '#00A5AF' $(if($rightWidth -lt 550){150}else{122})
  $palettes.SelectedIndex=[Array]::IndexOf($names,$birdPalette);Add-RetroSection $rightPanel '1. COLOR' '#00A5AF' $palettes
  $source=Get-MenuBirdImage $birdPalette $style
  $size=New-RetroSelector @('Small','Medium','Large') @($source,$source,$source) @(65,88,112) '#FA781B' 122;$size.SelectedIndex=$sizeIndex;Add-RetroSection $rightPanel '2. SIZE' '#FA781B' $size
  $modes=New-RetroSelector @('Active','Not-disturb') @($source,$source) @(84,84) '#BF1732' 116 @('Fly over all windows','Avoid the active window');$modes.SelectedIndex=if($mode -eq 'Active'){0}else{1};Add-RetroSection $rightPanel '3. MODE' '#BF1732' $modes
  $styles=New-RetroSelector @('Crystal','Retro Pixel') @($source,$source) @(86,86) '#006A76' 106;$styles.SelectedIndex=if($style -eq 'Crystal'){0}else{1};Add-RetroSection $rightPanel '4. STYLE' '#006A76' $styles
  $apply=[Windows.Controls.Button]::new();$apply.Content=([char]0x25c7)+'     CONFIRM     '+([char]0x25c7);$apply.FontFamily=[Windows.Media.FontFamily]::new('Consolas');$apply.FontSize=23;$apply.FontWeight='Bold';$apply.Height=48;$apply.Margin=[Windows.Thickness]::new(45,18,45,0);$apply.Background=Get-RetroBrush '#00616D';$apply.Foreground=[Windows.Media.Brushes]::White;$apply.BorderBrush=Get-RetroBrush '#123E43';$apply.BorderThickness=[Windows.Thickness]::new(2);$apply.IsDefault=$true;$rightPanel.Children.Add($apply) | Out-Null
  $apply.Template=[Windows.Markup.XamlReader]::Parse('<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" TargetType="Button"><Border x:Name="Frame" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="8"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Frame" Property="Background" Value="#007D89"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="Frame" Property="Background" Value="#03444C"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Frame" Property="BorderBrush" Value="#FFFFFF"/></Trigger></ControlTemplate.Triggers></ControlTemplate>')
  $panes.Children.Add((New-RetroPaper $rightPanel $rightWidth)) | Out-Null
  $scroll=[Windows.Controls.ScrollViewer]::new();$scroll.VerticalScrollBarVisibility='Auto';$scroll.HorizontalScrollBarVisibility='Disabled';$scroll.Content=$panes;$scroll.Margin=[Windows.Thickness]::new(6);$dialog.Content=$scroll
  $dialog.Tag=[pscustomobject]@{Palettes=$palettes;Size=$size;Mode=$modes;Style=$styles;Name=$nameField;Apply=$apply;Close=$close;AnimalBird=$animalBird;FoxImage=$fox;BirdCard=$birdCard;FoxCard=$foxCard;Summary=$summary;Startup=$startup;Panes=$panes;Animal='Hummingbird';Header=$header;BirdPalette=$birdPalette;FoxPalette='Silver';Updating=$false}
  foreach($selector in @($palettes,$size,$modes,$styles)){$selector.Add_SelectionChanged({param($sender,$eventArgs)$owner=[Windows.Window]::GetWindow($sender);if($owner -and $owner.Tag){Update-RetroMenuPreviews $owner.Tag}})}
  $dialog.Add_PreviewKeyDown({param($sender,$eventArgs)if($eventArgs.Key -eq 'Escape'){$sender.Close();$eventArgs.Handled=$true}})
  $dialog.Add_MouseLeftButtonDown({param($sender,$eventArgs)if($eventArgs.OriginalSource -is [Windows.Controls.TextBlock]){$sender.DragMove()}})
  if($animal -eq 'Fox'){$dialog.Tag.FoxPalette=$palette};Set-MenuAnimal $dialog.Tag $animal;return $dialog
}
function Save-AnimalMenuPreview($dialog,[string]$name){
  $dialog.UpdateLayout();$bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new([int]$dialog.ActualWidth,[int]$dialog.ActualHeight,96,96,[Windows.Media.PixelFormats]::Pbgra32);$bitmap.Render($dialog)
  $encoder=[Windows.Media.Imaging.PngBitmapEncoder]::new();$encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap));$stream=[IO.File]::Create((Join-Path $script:root ($name+'.png')));try{$encoder.Save($stream)}finally{$stream.Dispose()}
}
function Invoke-AnimalMenuTestButton($button){
  # Exercise Button.OnClick itself, including its native IsCancel behavior.
  $method=$button.GetType().GetMethod('OnClick',([Reflection.BindingFlags]::Instance -bor [Reflection.BindingFlags]::NonPublic))
  $method.Invoke($button,$null) | Out-Null
}
function Test-AnimalMenu {
  $before=@($script:companionSettings.PetName,$script:companionSettings.SizeIndex,$script:companionSettings.Palette,$script:companionSettings.FlightMode,$script:companionSettings.BirdStyle)
  Show-AppearanceWindow;$dialog=$script:appearanceWindow;$choices=$dialog.Tag;$dialog.UpdateLayout()
  Assert-Refinement ($choices.Name.Text -eq $before[0] -and $choices.Size.SelectedIndex -eq $before[1] -and (Get-MenuValue $choices.Palettes) -eq $before[2] -and (Get-MenuValue $choices.Mode) -eq $before[3] -and (Get-MenuValue $choices.Style) -eq $before[4]) 'Menu did not reopen with current settings.'
  Assert-Refinement ($choices.FoxCard.Child.Children[2].Text -eq 'CHOOSE FOX') 'Fox animal choice is missing.'
  Assert-Refinement ($choices.Palettes.Items.Count -eq 5 -and $choices.Size.Items.Count -eq 3 -and $choices.Mode.Items.Count -eq 2 -and $choices.Style.Items.Count -eq 2) 'Menu options missing.'
  foreach($selector in @($choices.Palettes,$choices.Size,$choices.Mode,$choices.Style)){
    Assert-Refinement ($selector.Focusable -and $selector.SelectedItem.IsSelected) 'Native keyboard/selected state missing.'
    foreach($item in $selector.Items){Assert-Refinement ($item.Content.Children[0].Source -and $item.Content.Children[0].ActualWidth -gt 0 -and $item.Content.Children[1].ActualHeight -gt 0) 'Picture card missing its preview or label.'}
  }
  Assert-Refinement ($choices.Apply.IsDefault -and $choices.Close.IsCancel) 'Enter/Escape semantics missing.'
  $choices.Palettes.SelectedIndex=0;$choices.Palettes.SelectedItem.Focus() | Out-Null
  $arrow=[Windows.Input.KeyEventArgs]::new([Windows.Input.Keyboard]::PrimaryDevice,[Windows.PresentationSource]::FromVisual($dialog),0,[Windows.Input.Key]::Right);$arrow.RoutedEvent=[Windows.Input.Keyboard]::KeyDownEvent;$choices.Palettes.SelectedItem.RaiseEvent($arrow)
  Assert-Refinement ($choices.Palettes.SelectedIndex -eq 1) 'Arrow-key card selection failed.'
  $choices.Palettes.SelectedIndex=2;$choices.Size.SelectedIndex=2;$choices.Mode.SelectedIndex=1;$choices.Style.SelectedIndex=1;$choices.Name.Text='Cancelled changes'
  Assert-Refinement ($choices.Summary.Text -eq 'Large  /  Not-disturb  /  Retro Pixel' -and $choices.AnimalBird.Source.PixelWidth -lt 48) 'Picture selections did not refresh previews.'
  Save-AnimalMenuPreview $dialog 'Hummingbird_v11-menu-pixel-selection'
  Invoke-AnimalMenuTestButton $choices.Close
  Assert-Refinement (-not $script:appearanceWindow -and $script:companionSettings.PetName -eq $before[0] -and $script:companionSettings.SizeIndex -eq $before[1] -and $script:companionSettings.Palette -eq $before[2] -and $script:companionSettings.FlightMode -eq $before[3] -and $script:companionSettings.BirdStyle -eq $before[4]) 'Cancel committed menu changes.'
  Show-AppearanceWindow;$escapeDialog=$script:appearanceWindow;$escapeDialog.Tag.Name.Text='Escape draft'
  $escape=[Windows.Input.KeyEventArgs]::new([Windows.Input.Keyboard]::PrimaryDevice,[Windows.PresentationSource]::FromVisual($escapeDialog),0,[Windows.Input.Key]::Escape);$escape.RoutedEvent=[Windows.Input.Keyboard]::PreviewKeyDownEvent;$escapeDialog.RaiseEvent($escape)
  Assert-Refinement (-not $script:appearanceWindow -and $script:companionSettings.PetName -eq $before[0]) 'Escape committed menu changes.'
  $compact=New-AnimalMenu $false $before[0] $before[1] $before[2] $before[3] $before[4] 640 500
  $compact.Show();$compact.UpdateLayout();Save-AnimalMenuPreview $compact 'Hummingbird_v11-menu-compact-top'
  $papers=$compact.Tag.Panes.Children;$firstPoint=$papers[0].TranslatePoint([Windows.Point]::new(0,0),$compact.Tag.Panes);$secondPoint=$papers[1].TranslatePoint([Windows.Point]::new(0,0),$compact.Tag.Panes)
  Assert-Refinement ($secondPoint.Y -gt $firstPoint.Y -and $papers[1].ActualWidth -le $compact.Width-24) 'Small-display panels do not stack.'
  $compact.Content.ScrollToBottom();$compact.UpdateLayout();Save-AnimalMenuPreview $compact 'Hummingbird_v11-menu-compact-options'
  $confirmPoint=$compact.Tag.Apply.TranslatePoint([Windows.Point]::new(0,0),$compact)
  Assert-Refinement ($confirmPoint.Y -ge 0 -and $confirmPoint.Y+$compact.Tag.Apply.ActualHeight -le $compact.ActualHeight) 'Compact Confirm cannot be reached.'
  $compact.Close()
  $script:confirmMenuWindow=New-AnimalMenu $true 'Draft' 2 'Rufous' 'Active' 'Retro Pixel'
  $script:confirmMenuWindow.Tag.Apply.Add_Click({param($sender,$eventArgs)[Windows.Window]::GetWindow($sender).DialogResult=$true})
  $script:confirmMenuTimer=[Windows.Threading.DispatcherTimer]::new();$script:confirmMenuTimer.Interval=[timespan]::FromMilliseconds(150)
  $script:confirmMenuTimer.Add_Tick({param($sender,$eventArgs)$sender.Stop();Invoke-AnimalMenuTestButton $script:confirmMenuWindow.Tag.Apply});$script:confirmMenuTimer.Start()
  $confirmed=$script:confirmMenuWindow.ShowDialog();Assert-Refinement ($confirmed -and $script:confirmMenuWindow.Tag.Size.SelectedIndex -eq 2 -and (Get-MenuValue $script:confirmMenuWindow.Tag.Style) -eq 'Retro Pixel') 'Startup Confirm lost selected settings.'
  $script:confirmMenuWindow=$null
  [Console]::WriteLine('PASS: retro animal chooser, available fox choice, all settings reopen, live picture refresh, native keyboard selectors, cancel without changes, stacked small-screen layout and reachable Confirm.')
}
