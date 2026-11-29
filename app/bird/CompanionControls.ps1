# Live appearance, flight modes, monitor containment, and restrained effects.
$script:idleSpeed=396.0
$script:nextSpeedChange=[datetime]::MinValue
$script:nextScreenCheck=[datetime]::MinValue
$script:appearanceWindow=$null

function Test-ScreenCoverage([double]$x,[double]$y,[double]$width,[double]$height) {
  $remaining=@([System.Windows.Rect]::new($x,$y,$width,$height))
  foreach ($display in $screens) {
    $b=$display.Bounds; $cover=[System.Windows.Rect]::new($b.Left-$left,$b.Top-$top,$b.Width,$b.Height)
    $next=@(foreach ($part in $remaining) {
      $hit=[System.Windows.Rect]::Intersect($part,$cover)
      if ($hit.IsEmpty -or $hit.Width -le 0 -or $hit.Height -le 0) { $part; continue }
      if ($hit.Top -gt $part.Top) { [System.Windows.Rect]::new($part.Left,$part.Top,$part.Width,$hit.Top-$part.Top) }
      if ($hit.Bottom -lt $part.Bottom) { [System.Windows.Rect]::new($part.Left,$hit.Bottom,$part.Width,$part.Bottom-$hit.Bottom) }
      if ($hit.Left -gt $part.Left) { [System.Windows.Rect]::new($part.Left,$hit.Top,$hit.Left-$part.Left,$hit.Height) }
      if ($hit.Right -lt $part.Right) { [System.Windows.Rect]::new($hit.Right,$hit.Top,$part.Right-$hit.Right,$hit.Height) }
    })
    $remaining=$next
    if ($remaining.Count -eq 0) { return $true }
  }
  return $false
}

function Get-ScreenPoint([double]$x,[double]$y,[double]$width,[double]$height) {
  if (Test-ScreenCoverage $x $y $width $height) { return ,@($x,$y) }
  $points=@(foreach ($display in $screens) {
    $b=$display.Bounds
    if ($b.Width -lt $width -or $b.Height -lt $height) { continue }
    $px=[Math]::Max($b.Left-$left,[Math]::Min($b.Right-$left-$width,$x))
    $py=[Math]::Max($b.Top-$top,[Math]::Min($b.Bottom-$top-$height,$y))
    [pscustomobject]@{ X=$px; Y=$py; Distance=[Math]::Pow($px-$x,2)+[Math]::Pow($py-$y,2) }
  })
  if ($points.Count -eq 0) { return ,@(0.0,0.0) }
  $best=$points | Sort-Object Distance | Select-Object -First 1
  return ,@($best.X,$best.Y)
}

function Update-ConnectedScreens {
  if ((Get-Date) -lt $script:nextScreenCheck) { return }
  $script:nextScreenCheck=(Get-Date).AddSeconds(1)
  $current=@(Get-ConnectedScreens)
  $signature=($current | ForEach-Object { $_.DeviceName+':'+$_.Bounds.ToString() }) -join '|'
  if ($signature -eq $script:screenSignature) { return }
  $script:screenSignature=$signature
  $script:screens=$current
  $script:left=($current | ForEach-Object { $_.Bounds.Left } | Measure-Object -Minimum).Minimum
  $script:top=($current | ForEach-Object { $_.Bounds.Top } | Measure-Object -Minimum).Minimum
  $script:right=($current | ForEach-Object { $_.Bounds.Right } | Measure-Object -Maximum).Maximum
  $script:bottom=($current | ForEach-Object { $_.Bounds.Bottom } | Measure-Object -Maximum).Maximum
  $window.Left=$left; $window.Top=$top; $window.Width=$right-$left; $window.Height=$bottom-$top
  $fit=($current | ForEach-Object { [Math]::Min($_.Bounds.Width,$_.Bounds.Height) } | Measure-Object -Maximum).Maximum
  if ($bird.Width -gt $fit) { $bird.Width=$fit; $bird.Height=$fit; $script:bathActor.Width=$fit; $script:bathActor.Height=$fit }
  $script:activeRect=$null; $script:nextWindowPoll=[datetime]::MinValue
  if ($script:bath) { $script:bath=$null; $waterfall.Visibility='Collapsed'; $script:bathActor.Visibility='Collapsed'; $bird.Opacity=1; Show-State 'idle' '' }
  Set-Position $bird ([System.Windows.Controls.Canvas]::GetLeft($bird)) ([System.Windows.Controls.Canvas]::GetTop($bird))
  if ($script:birdRuntime.State -eq 'resting') { Place-RestBranch }
  if ($script:birdRuntime.State -eq 'sleeping') { Place-SleepingBird }
  Choose-RoamTarget
}

function Set-FlightMode([string]$mode) {
  if ($mode -notin @('Not-disturb','Active')) { throw 'Choose Not-disturb or Active.' }
  $script:companionSettings.FlightMode=$mode; $script:activeRect=$null; $script:nextWindowPoll=[datetime]::MinValue
  Choose-RoamTarget
}

function Show-AppearanceWindow {
  if ($script:appearanceWindow -and $script:appearanceWindow.IsVisible) { $script:appearanceWindow.Activate() | Out-Null; return }
  $dialog=New-AnimalMenu $false $script:companionSettings.PetName $script:companionSettings.SizeIndex $script:companionSettings.Palette $script:companionSettings.FlightMode $script:companionSettings.BirdStyle
  $dialog.Tag.Apply.Add_Click({param($sender,$eventArgs)
    $owner=[Windows.Window]::GetWindow($sender);$choices=$owner.Tag
    if($choices.Animal -eq 'Fox'){Request-CompanionSwitch $choices;$owner.Close();$window.Close();return}
    Set-PetAppearance $choices.Size.SelectedIndex ([string]$choices.Palettes.SelectedItem.Tag)
    Set-FlightMode (Get-MenuValue $choices.Mode)
    Set-BirdStyle (Get-MenuValue $choices.Style)
    $script:companionSettings.PetName=if([string]::IsNullOrWhiteSpace($choices.Name.Text)){'Pip'}else{$choices.Name.Text.Trim()}
    $script:tray.Text=$script:companionSettings.PetName.Substring(0,[Math]::Min(40,$script:companionSettings.PetName.Length))+' - Desktop Companions'
    $trayHeader.Text=$script:companionSettings.PetName+' - companion menu'
    $owner.Close()
  })
  $script:appearanceWindow=$dialog
  $dialog.Add_Closed({ $script:appearanceWindow=$null })
  $dialog.Show(); $dialog.Activate() | Out-Null
}

function Initialize-CompanionControls {
  foreach ($entry in @($menu.Items | Where-Object { $_.Header -in @('Size','Color') })) { $menu.Items.Remove($entry) }
  foreach ($entry in @($trayMenu.Items | Where-Object { $_.Text -in @('Size','Color') })) { $trayMenu.Items.Remove($entry); $entry.Dispose() }
  $appearance=[System.Windows.Controls.MenuItem]::new(); $appearance.Header='Change appearance'; $appearance.Add_Click({ Show-AppearanceWindow }); $menu.Items.Insert($menu.Items.Count-1,$appearance)
  $trayAppearance=[System.Windows.Forms.ToolStripMenuItem]::new('Change appearance'); $trayAppearance.Add_Click({ Show-AppearanceWindow }); $trayMenu.Items.Insert($trayMenu.Items.Count-1,$trayAppearance)
  $menu.FontSize=9
  foreach ($entry in $menu.Items) { $entry.MinHeight=20; $entry.Padding=[System.Windows.Thickness]::new(4,2,4,2) }
  $trayHeader.ImageScaling='SizeToFit'; $trayMenu.ImageScalingSize=[System.Drawing.Size]::new(8,8)
  $script:splashLayer=[System.Windows.Controls.Canvas]::new(); $script:splashLayer.Width=$bird.Width; $script:splashLayer.Height=$bird.Height; $script:splashLayer.IsHitTestVisible=$false; $script:splashLayer.Visibility='Collapsed'
  for($i=0;$i -lt 12;$i++) {
    $drop=[System.Windows.Shapes.Rectangle]::new(); $drop.Width=3; $drop.Height=5; $drop.Fill=[System.Windows.Media.BrushConverter]::new().ConvertFromString($(if($i%2){'#D9FAFF'}else{'#6BCCFA'})); $script:splashLayer.Children.Add($drop) | Out-Null
  }
  $canvas.Children.Add($script:splashLayer) | Out-Null; [System.Windows.Controls.Panel]::SetZIndex($script:splashLayer,13)
  $window.Add_Closed({ if ($script:appearanceWindow) { $script:appearanceWindow.Close() } })
  Update-RestMenus; Update-ConnectedScreens
}

function Update-BathSplashes([double]$elapsed) {
  if (-not $script:splashLayer) { return }
  if (-not $script:bath -or $script:bath.Stage -ne 'splash') { $script:splashLayer.Visibility='Collapsed'; return }
  $script:splashLayer.Visibility='Visible'
  Set-Position $script:splashLayer $script:bath.ActorX $script:bath.Y
  $scale=$bird.Width/120.8
  for($i=0;$i -lt $script:splashLayer.Children.Count;$i++) {
    $drop=$script:splashLayer.Children[$i]; $phase=(($elapsed-$script:bath.Born+$i*83)%900)/900.0
    $side=if($i%2){-1}else{1}; $side*=$script:bath.Mirror
    $drop.Width=3*$scale; $drop.Height=(3+$i%3)*$scale
    $dx=$side*$bird.Width*(.08+$phase*.42); $dy=-$bird.Height*.48*[Math]::Sin($phase*[Math]::PI)+$phase*$bird.Height*.15
    Set-Position $drop ($bird.Width*.5+$dx) ($bird.Height*.55+$dy)
    $drop.Opacity=[Math]::Sin($phase*[Math]::PI)
  }
}

function Get-EffectOpacity([double]$age,[double]$lifetime) {
  $t=[Math]::Max(0.0,[Math]::Min(1.0,[Math]::Min($age/450.0,($lifetime-$age)/700.0)))
  return $t*$t*(3-2*$t)
}

function Test-DragReady([bool]$captured,[bool]$dragging,[double]$heldSeconds) {
  return $captured -and -not $dragging -and $heldSeconds -ge 0.5
}

function Test-CompanionControls {
  Assert-Refinement ((Test-DragReady $true $false .5) -and -not (Test-DragReady $true $false .49) -and -not (Test-DragReady $false $false 1)) 'Half-second drag threshold failed.'
  Assert-Refinement ([Math]::Abs($menu.FontSize-11.7) -lt .01 -and @($menu.Items | Where-Object Header -eq 'Change appearance').Count -eq 1) 'Compact appearance menu failed.'
  Assert-Refinement ((Get-EffectOpacity 0 3000) -eq 0 -and (Get-EffectOpacity 200 3000) -gt 0 -and (Get-EffectOpacity 1000 3000) -eq 1 -and (Get-EffectOpacity 3000 3000) -eq 0) 'Effect fades failed.'
  $heartCount=$script:heartBursts
  $click=[System.Windows.Input.MouseButtonEventArgs]::new([System.Windows.Input.Mouse]::PrimaryDevice,0,[System.Windows.Input.MouseButton]::Left); $click.RoutedEvent=[System.Windows.UIElement]::MouseLeftButtonUpEvent
  $bird.RaiseEvent($click)
  Assert-Refinement ($script:heartBursts -gt $heartCount) 'Bird click handler failed.'
  $heart=@($script:clouds | Where-Object Kind -eq 'Hearts')[0]
  Assert-Refinement ([Math]::Abs([System.Windows.Controls.Canvas]::GetLeft($heart.Element)+$heart.Element.Width/2-([System.Windows.Controls.Canvas]::GetLeft($bird)+$bird.Width/2)) -lt .01) 'Heart is not centered.'
  Start-Spider
  $click=[System.Windows.Input.MouseButtonEventArgs]::new([System.Windows.Input.Mouse]::PrimaryDevice,0,[System.Windows.Input.MouseButton]::Left); $click.RoutedEvent=[System.Windows.UIElement]::MouseLeftButtonDownEvent
  $spider.RaiseEvent($click)
  Assert-Refinement (-not $script:spiderActive -and $spider.Visibility -eq 'Collapsed') 'Spider click handler failed.'
  foreach ($speed in @(396.0,264.0,198.0)) {
    $script:idleSpeed=$speed; $script:nextSpeedChange=(Get-Date).AddMinutes(1)
    Assert-Refinement ((Get-PetSpeed) -eq $speed) 'Idle speed tier failed.'
  }
  $script:nextSpeedChange=[datetime]::MinValue
  $savedScreens=$screens; $savedLeft=$left; $savedTop=$top; $savedRect=$script:activeRect
  try {
    $script:left=-800.0; $script:top=-200.0
    $script:screens=@([pscustomobject]@{ Bounds=[System.Windows.Rect]::new(-800,-200,800,600) },[pscustomobject]@{ Bounds=[System.Windows.Rect]::new(100,100,1000,800) })
    foreach ($point in @(@(-9999,-9999),@(500,750),@(850,0),@(9000,9000))) {
      $p=Get-ScreenPoint $point[0] $point[1] $bird.Width $bird.Height
      Assert-Refinement (Test-ScreenCoverage $p[0] $p[1] $bird.Width $bird.Height) 'Monitor-gap clamp failed.'
    }
    Assert-Refinement (-not (Test-ScreenCoverage 750 450 200 200)) 'Gap was treated as a screen.'
    $script:screens=@($script:screens[0]); $p=Get-ScreenPoint 1900 900 $bird.Width $bird.Height
    Assert-Refinement (Test-ScreenCoverage $p[0] $p[1] $bird.Width $bird.Height) 'Disconnected screen recovery failed.'
  } finally { $script:screens=$savedScreens; $script:left=$savedLeft; $script:top=$savedTop; $script:activeRect=$savedRect }
  $script:activeRect=[System.Windows.Rect]::new(400,250,600,500)
  $script:companionSettings.FlightMode='Active'; $p=Get-SafeFlightTarget 600 400
  Assert-Refinement ($p[0] -eq 600 -and $p[1] -eq 400) 'Active mode avoids windows.'
  $script:companionSettings.FlightMode='Not-disturb'; $p=Get-SafeFlightTarget 600 400
  Assert-Refinement ($p[0] -ne 600 -or $p[1] -ne 400) 'Not-disturb mode crosses the active window.'
  $script:activeRect=$savedRect
  $trayAppearance=@($trayMenu.Items | Where-Object Text -eq 'Change appearance')[0]; $trayAppearance.PerformClick()
  $script:appearanceWindow.UpdateLayout()
  Save-AnimalMenuPreview $script:appearanceWindow 'Hummingbird_v11-appearance-menu'
  $script:appearanceWindow.Close()
  [Console]::WriteLine('PASS: appearance handlers, mode switching, compact menu, fade envelope, three speed tiers, monitor gaps, negative origins and display removal.')
}
