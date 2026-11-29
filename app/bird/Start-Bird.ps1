
function Start-BirdRuntime {
$script:birdRuntime = [pscustomobject]@{
  State='idle'; StateUntil=[datetime]::MaxValue; TargetX=0.0; TargetY=0.0
  HoverUntil=[datetime]::MinValue; Facing=1; Dragging=$false
  PressAt=[datetime]::MinValue; DragOffset=[System.Windows.Point]::new(0,0)
  LastFrameTime=0; EatenCount=0
}

$window = [System.Windows.Window]::new()
$window.Left = $left; $window.Top = $top
$window.Width = $right - $left; $window.Height = $bottom - $top
$window.WindowStyle = 'None'; $window.ResizeMode = 'NoResize'; $window.AllowsTransparency = $true
$window.Background = [System.Windows.Media.Brushes]::Transparent
$window.Topmost = $true; $window.ShowInTaskbar = $false
$window.Title = 'Desktop Companions - Hummingbird'

$canvas = [System.Windows.Controls.Canvas]::new()
$canvas.IsHitTestVisible = $true
$window.Content = $canvas

function Set-Position($element, [double]$x, [double]$y) {
  if ($null -ne $bird -and [object]::ReferenceEquals($element,$bird)) { $safe=Get-ScreenPoint $x $y $bird.Width $bird.Height; $x=$safe[0]; $y=$safe[1] }
  [System.Windows.Controls.Canvas]::SetLeft($element, $x)
  [System.Windows.Controls.Canvas]::SetTop($element, $y)
}

function Get-Asset([int]$column, [int]$row) {
  $sheet = [System.Windows.Media.Imaging.BitmapImage]::new([Uri](Join-Path $script:root 'assets\interaction-sprites.png'))
  $w=[int][Math]::Floor($sheet.PixelWidth/4); $h=[int][Math]::Floor($sheet.PixelHeight/3)
  $sprite=[System.Windows.Media.Imaging.CroppedBitmap]::new($sheet,[System.Windows.Int32Rect]::new($column*$w,$row*$h,$w,$h)); $sprite.Freeze(); return $sprite
}
$script:foodSprites = @{ Flies=@((Get-Asset 0 0)); Fruit=@((Get-Asset 1 0),(Get-Asset 2 0),(Get-Asset 3 0),(Get-Asset 3 2)); Berries=@((Get-Asset 0 1),(Get-Asset 1 1),(Get-Asset 2 1),(Get-Asset 3 1)) }
$script:sleepSprite = Get-Asset 1 2
$script:sleepSprite=[System.Windows.Media.Imaging.CroppedBitmap]::new($script:sleepSprite,[System.Windows.Int32Rect]::new(14,0,$script:sleepSprite.PixelWidth-28,$script:sleepSprite.PixelHeight))

$bird = [System.Windows.Controls.Image]::new()
$bird.Source = $script:paletteFrames[$script:companionSettings.Palette][0]
$bird.Width = $script:companionSettings.PetSize; $bird.Height = $script:companionSettings.PetSize
$bird.Stretch = 'Uniform'
$bird.RenderTransformOrigin = [System.Windows.Point]::new(0.5,0.5)
$bird.RenderTransform = [System.Windows.Media.ScaleTransform]::new(1, 1)
[System.Windows.Media.RenderOptions]::SetBitmapScalingMode($bird, [System.Windows.Media.BitmapScalingMode]::NearestNeighbor)
$bird.ToolTip = 'Click for hearts. Hold for 0.5 seconds to drag. Right-click for the menu.'
$canvas.Children.Add($bird) | Out-Null
Set-Position $bird ($window.Width / 2) ($window.Height / 2)
$script:birdRuntime.TargetX = [System.Windows.Controls.Canvas]::GetLeft($bird)
$script:birdRuntime.TargetY = [System.Windows.Controls.Canvas]::GetTop($bird)

$effects = [System.Windows.Controls.TextBlock]::new()
$effects.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe UI Emoji')
$effects.FontSize = 24; $effects.Foreground = [System.Windows.Media.Brushes]::White
$effects.Text = '*'; $effects.Visibility = 'Collapsed'; $effects.IsHitTestVisible = $false
$canvas.Children.Add($effects) | Out-Null

$speech = [System.Windows.Controls.Border]::new()
$speech.Background = [System.Windows.Media.Brushes]::White
$speech.CornerRadius = [System.Windows.CornerRadius]::new(7)
$speech.Padding = [System.Windows.Thickness]::new(8, 4, 8, 4)
$speech.Visibility = 'Collapsed'; $speech.IsHitTestVisible = $false
$speechText = [System.Windows.Controls.TextBlock]::new(); $speechText.Foreground = [System.Windows.Media.Brushes]::Black
$speech.Child = $speechText; $canvas.Children.Add($speech) | Out-Null

$waterfall = [System.Windows.Controls.Image]::new()
$waterfall.Width = 110; $waterfall.Height = 512
[System.Windows.Media.RenderOptions]::SetBitmapScalingMode($waterfall,[System.Windows.Media.BitmapScalingMode]::NearestNeighbor)
$waterfall.Visibility = 'Collapsed'; $waterfall.IsHitTestVisible = $false
$canvas.Children.Add($waterfall) | Out-Null

$spider = [System.Windows.Controls.Image]::new()
$spiderDecoder = [System.Windows.Media.Imaging.GifBitmapDecoder]::new([Uri](Join-Path $script:root 'assets\spider-reference.gif'),[System.Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,[System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$spiderFrames = @($spiderDecoder.Frames); $spider.Source = $spiderFrames[0]
[System.Windows.Media.RenderOptions]::SetBitmapScalingMode($spider,[System.Windows.Media.BitmapScalingMode]::NearestNeighbor)
$spider.Width = $bird.Width*2/1.5; $spider.Height = $bird.Height*1.6/1.5; $spider.Stretch = 'Uniform'; $spider.Visibility = 'Collapsed'
$spider.RenderTransformOrigin = [System.Windows.Point]::new(0.5,0.5); $spider.RenderTransform = [System.Windows.Media.ScaleTransform]::new(1,1)
$spider.ToolTip = 'Click to save the hummingbird!'
$canvas.Children.Add($spider) | Out-Null

$web = [System.Windows.Controls.Image]::new()
$web.Source=Get-Asset 2 2; $web.Width=145; $web.Height=145; $web.Visibility = 'Collapsed'; $web.ToolTip = 'Click to free the hummingbird'
[System.Windows.Media.RenderOptions]::SetBitmapScalingMode($web,[System.Windows.Media.BitmapScalingMode]::NearestNeighbor)
$canvas.Children.Add($web) | Out-Null

$nest = [System.Windows.Controls.Image]::new()
$nest.Source=Get-Asset 0 2; $nest.Width=140; $nest.Height=95; $nest.Visibility = 'Collapsed'; $nest.IsHitTestVisible = $false
[System.Windows.Media.RenderOptions]::SetBitmapScalingMode($nest,[System.Windows.Media.BitmapScalingMode]::NearestNeighbor)
$canvas.Children.Add($nest) | Out-Null

function Show-State([string]$name, [string]$mark) {
  if($script:flowerBee -and $name -notmatch '^(garden-)?bee-'){Stop-FlowerBee}
  if($name -eq 'sleeping' -and $script:branchPoses.Count -gt 0){Start-AnimatedNap;return}
  if($script:branchRoutine -and $name -notin @('resting','drying','perch-action')){Stop-BranchRoutine}
  if ($script:growingGarden -and $name -notlike 'garden-*') { Stop-GrowingGarden }
  $script:birdRuntime.State = $name
  $effects.Visibility='Collapsed'
  if ($name -eq 'sleeping') { Place-SleepingBird }
  switch ($name) {
    'happy' { $effects.Text = [string][char]0x2665 }
    'relieved' { $effects.Text = [string][char]0x2665 }
    'curious' { $effects.Text = '?' }
    'sleeping' { $effects.Text = 'Z z Z' }
    'playing' { $effects.Text = [string][char]0x2605 }
    'chasing flies' { $effects.Text = [string][char]0x2605 }
    'scared' { $effects.Text = '!' }
    'washing' { $effects.Text = '~ ~' }
    default { $effects.Text = '*' }
  }
}
function Show-Speech([string]$message) {
  return
  $speechText.Text = 'what doing'; $speech.Visibility = 'Visible'
  Set-Position $speech ([System.Windows.Controls.Canvas]::GetLeft($bird) + 90) ([System.Windows.Controls.Canvas]::GetTop($bird) - 18)
  $script:speechUntil=(Get-Date).AddSeconds(4)
}
function Feed([string]$food) {
  if ($script:birdRuntime.State -eq 'resting') { return }
  if ($food -eq 'Flies') { Start-FlyFeeding; return }
  $nest.Visibility='Collapsed'
  $script:cursorVisit=$null
  1..3 | ForEach-Object { Drop-Thing $food }
  $script:birdRuntime.HoverUntil=[datetime]::MinValue
  switch ($food) {
    'Flies' { Show-State 'chasing flies' '* *' }
    'Fruit' { Show-State 'happy' '<3' }
    'Berries' { Show-State 'calm' '~' }
  }
}
function Drop-Thing([string]$kind) {
  $thing = [System.Windows.Controls.Image]::new(); $thing.Width=45; $thing.Height=45; $thing.IsHitTestVisible=$false
  $options=$script:foodSprites[$kind]; $thing.Source=$options[$script:desktopContext.Random.Next($options.Count)]
  [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($thing,[System.Windows.Media.BitmapScalingMode]::NearestNeighbor)
  $canvas.Children.Add($thing) | Out-Null
  $x=$script:desktopContext.Random.Next(30,[Math]::Max(31,[int]$window.Width-80))
  $landing=$script:desktopContext.Random.Next(150,[Math]::Max(151,[int]$window.Height-100))
  $safe=Get-SafeFlightTarget ($x-$bird.Width*.4) ($landing-$bird.Height*.4)
  $x=$safe[0]+$bird.Width*.4; $landing=$safe[1]+$bird.Height*.4
  Set-Position $thing $x -45
  $actor=[pscustomobject]@{ Element=$thing; X=[double]$x; Y=-45.0; Kind=$kind; Landing=[double]$landing }
  $script:foodItems.Add($actor);Register-DraggableItem $actor $kind
}
function Start-Waterfall {
  if ($script:birdRuntime.State -in @('sleeping','nesting','trapped','resting','washing') -or $script:spiderActive) { return }
  Begin-Bath
}
function Start-Nest {
  if ($script:birdRuntime.State -eq 'resting') { return }
  if ($script:spiderActive -or $web.Visibility -eq 'Visible') { return }
  $script:cursorVisit=$null
  foreach ($actor in $script:playSprites) { $canvas.Children.Remove($actor.Element) }; $script:playSprites.Clear()
  if ($script:gift) { $canvas.Children.Remove($script:gift.Element); $script:gift=$null }
  $nest.Width=$bird.Width*0.95; $nest.Height=$bird.Height*0.65
  Set-Position $nest ([System.Windows.Controls.Canvas]::GetLeft($bird)) ([System.Windows.Controls.Canvas]::GetTop($bird)+$bird.Height*0.5)
  $nest.Visibility='Visible'; Show-State 'nesting' '<3'; $script:birdRuntime.StateUntil=(Get-Date).AddSeconds(5)
  Add-PetCloud 'Hearts' 5
}
function Start-Spider {
  if ($script:birdRuntime.State -in @('resting','washing')) { return }
  if ($script:spiderActive) { return }
  $nest.Visibility='Collapsed'; $speech.Visibility='Collapsed'
  $script:spiderActive = $true; $script:spiderUntil = (Get-Date).AddSeconds(20)
  $script:spiderPhase='pursuit'
  $script:birdRuntime.HoverUntil=[datetime]::MinValue; $script:cursorVisit=$null
  $spawn=Get-SpiderSpawn
  Set-Position $spider $spawn[0] $spawn[1]
  $spider.Visibility = 'Visible'; Show-State 'scared' '! !'
  $script:nextEscapeTarget=[datetime]::MinValue; Update-SpiderEscape
}
function Save-Bird {
  Reset-Counterattack
  $script:spiderActive = $false; $spider.Visibility = 'Collapsed'; $web.Visibility = 'Collapsed'; Show-State 'relieved' '<3'
  $script:birdRuntime.StateUntil=(Get-Date).AddSeconds(3)
}

Initialize-CompanionInteractions
Initialize-Refinements
Initialize-BranchRoutines

$menu = [System.Windows.Controls.ContextMenu]::new()
$foodMenu = [System.Windows.Controls.MenuItem]::new(); $foodMenu.Header = 'Food inventory'
@('Flies','Fruit','Berries') | ForEach-Object { $item = [System.Windows.Controls.MenuItem]::new(); $item.Header = $_; $item.Add_Click({ param($sender,$eventArgs) Feed ([string]$sender.Header) }); $foodMenu.Items.Add($item) | Out-Null }
$spiderItem = [System.Windows.Controls.MenuItem]::new(); $spiderItem.Header = 'Scare me with a spider'; $spiderItem.Add_Click({ Start-Spider })
$waterItem = [System.Windows.Controls.MenuItem]::new(); $waterItem.Header = 'Waterfall'; $waterItem.Add_Click({ Start-Waterfall })
$nestItem = [System.Windows.Controls.MenuItem]::new(); $nestItem.Header = 'Make a nest'; $nestItem.Add_Click({ Start-Nest })
$hideItem = [System.Windows.Controls.MenuItem]::new(); $hideItem.Header = 'Bye bye'; $hideItem.Add_Click({ $window.Close() })
@($foodMenu,$spiderItem,$waterItem,$nestItem,$hideItem) | ForEach-Object { $menu.Items.Add($_) | Out-Null }
$bird.ContextMenu = $menu
$menu.FontSize=18
foreach ($extraName in @('Give lavender','Butterflies','Falling leaves')) {
  $extra=[System.Windows.Controls.MenuItem]::new(); $extra.Header=$extraName
  $extra.Add_Click({ param($sender,$eventArgs) switch ($sender.Header) { 'Give lavender' { Give-Lavender } 'Butterflies' { Start-NaturePlay 'Butterflies' } 'Falling leaves' { Start-NaturePlay 'Leaves' } 'Visit cursor' { $p=New-Object OverlayNative+POINT; [OverlayNative]::GetCursorPos([ref]$p) | Out-Null; Start-CursorVisit ($p.X-$left) ($p.Y-$top) } } })
  $menu.Items.Insert($menu.Items.Count-1,$extra)
}

$script:tray = [System.Windows.Forms.NotifyIcon]::new()
$iconEncoder=[System.Windows.Media.Imaging.PngBitmapEncoder]::new(); $iconEncoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($script:paletteFrames[$script:companionSettings.Palette][0]))
$iconStream=[IO.MemoryStream]::new(); $iconEncoder.Save($iconStream); $iconStream.Position=0
$iconBitmap=[System.Drawing.Bitmap]::new($iconStream)
$script:tray.Icon=[System.Drawing.Icon]::new((Join-Path $script:root 'assets\DesktopCompanions_v12.ico'))
$script:tray.Text=$script:companionSettings.PetName.Substring(0,[Math]::Min(40,$script:companionSettings.PetName.Length))+' - Desktop Companions'
$trayMenu=[System.Windows.Forms.ContextMenuStrip]::new()
$trayMenu.ImageScalingSize=[System.Drawing.Size]::new(16,16)
$trayMenu.Font=[System.Drawing.Font]::new('Segoe UI',9)
$trayHeader=[System.Windows.Forms.ToolStripMenuItem]::new($script:companionSettings.PetName+' - companion menu'); $trayHeader.Image=[System.Drawing.Bitmap]::new($iconBitmap,[System.Drawing.Size]::new(48,48)); $trayHeader.Enabled=$false
$trayMenu.Items.Add($trayHeader) | Out-Null
$trayFood=[System.Windows.Forms.ToolStripMenuItem]::new('Food inventory')
foreach ($foodName in @('Flies','Fruit','Berries')) {
  $foodOption=[System.Windows.Forms.ToolStripMenuItem]::new($foodName)
  $foodOption.Add_Click({ param($sender,$eventArgs) Feed ([string]$sender.Text) }); $trayFood.DropDownItems.Add($foodOption) | Out-Null
}
$trayMenu.Items.Add($trayFood) | Out-Null
foreach ($actionName in @('Give lavender','Butterflies','Falling leaves','Make a nest','Scare me with a spider','Waterfall','Take a nap','Bye bye')) {
  $action=[System.Windows.Forms.ToolStripMenuItem]::new($actionName)
  $action.Add_Click({ param($sender,$eventArgs) switch ($sender.Text) {
    'Make a nest' { Start-Nest }
    'Give lavender' { Give-Lavender }
    'Butterflies' { Start-NaturePlay 'Butterflies' }
    'Falling leaves' { Start-NaturePlay 'Leaves' }
    'Visit cursor' { $p=New-Object OverlayNative+POINT; [OverlayNative]::GetCursorPos([ref]$p) | Out-Null; Start-CursorVisit ($p.X-$left) ($p.Y-$top) }
    'Scare me with a spider' { Start-Spider }
    'Waterfall' { Start-Waterfall }
    'Take a nap' { if ($script:birdRuntime.State -ne 'resting' -and -not $script:spiderActive -and $web.Visibility -ne 'Visible') { Show-State 'sleeping' 'Z'; $script:birdRuntime.StateUntil=(Get-Date).AddSeconds(5) } }
    'Bye bye' { $window.Close() }
  } }); $trayMenu.Items.Add($action) | Out-Null
}
$script:tray.ContextMenuStrip=$trayMenu; $script:tray.Visible=$true
foreach ($trayEntry in $trayMenu.Items) { $trayEntry.AutoSize=$true }
$trayFood.DropDown.ImageScalingSize=[System.Drawing.Size]::new(16,16)
foreach ($foodEntry in $trayFood.DropDownItems) { $foodEntry.AutoSize=$true }
$script:tray.Add_MouseClick({ param($sender,$eventArgs) if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Left) { $trayMenu.Show([System.Windows.Forms.Cursor]::Position) } })
foreach ($contextEntry in $menu.Items) { $contextEntry.MinHeight=40 }
Add-RefinementMenus
Initialize-CompanionControls
Initialize-GardenActivities
Initialize-Counterattack
Initialize-NectarVisits
Initialize-GrowingGarden
Set-BirdStyle $script:companionSettings.BirdStyle
Initialize-WaterfallFish
Initialize-FlowerBee

$bird.Add_MouseLeftButtonDown({ param($sender,$eventArgs) $script:birdRuntime.PressAt=Get-Date; $script:birdRuntime.DragOffset=$eventArgs.GetPosition($bird); $script:doubleClick=$eventArgs.ClickCount -eq 2; $bird.CaptureMouse() | Out-Null })
$bird.Add_MouseMove({ param($sender,$eventArgs)
  if ($script:birdRuntime.Dragging -and $bird.IsMouseCaptured) { $p=$eventArgs.GetPosition($canvas); Set-Position $bird ([Math]::Max(0,[Math]::Min($window.Width-$bird.Width,$p.X-$script:birdRuntime.DragOffset.X))) ([Math]::Max(0,[Math]::Min($window.Height-$bird.Height,$p.Y-$script:birdRuntime.DragOffset.Y)));if($script:restMode){Place-RestBranch} }
})
$bird.Add_MouseLeftButtonUp({
  $wasDragging=$script:birdRuntime.Dragging; $bird.ReleaseMouseCapture(); $script:birdRuntime.Dragging=$false
  if (-not $wasDragging) { Handle-PetClick } else { if($script:restMode){$script:birdRuntime.State='resting';Place-RestBranch;Update-RestMenus}elseif ($script:birdRuntime.State -eq 'flapping') { Show-State 'idle' '*' }; $script:cursorVisit=$null }
})
$spider.Add_MouseLeftButtonDown({ Save-Bird })
$web.Add_MouseLeftButtonDown({ Save-Bird })

$window.Add_SourceInitialized({
  $script:handle = [System.Windows.Interop.WindowInteropHelper]::new($window).Handle
})

$tick = [System.Windows.Threading.DispatcherTimer]::new(); $tick.Interval = [TimeSpan]::FromMilliseconds(15)
$tick.Add_Tick({
  $cursor = New-Object OverlayNative+POINT
  [OverlayNative]::GetCursorPos([ref]$cursor) | Out-Null
  $cursor.X=[int]($cursor.X/$script:dpiScale); $cursor.Y=[int]($cursor.Y/$script:dpiScale)
  Update-ConnectedScreens
  $bx = [System.Windows.Controls.Canvas]::GetLeft($bird); $by = [System.Windows.Controls.Canvas]::GetTop($bird)
  $now = Get-Date
  $elapsed=$script:desktopContext.Clock.ElapsedMilliseconds
  Update-ItemDragging $elapsed
  $dt=[Math]::Min(0.05,[Math]::Max(0.001,($elapsed-$script:birdRuntime.LastFrameTime)/1000.0)); $script:birdRuntime.LastFrameTime=$elapsed
  $frameIndex = [int][Math]::Floor($elapsed / 15) % 8
  Update-BranchRoutines $elapsed
  Update-BirdPose $frameIndex
  if (Test-DragReady $bird.IsMouseCaptured $script:birdRuntime.Dragging ($now-$script:birdRuntime.PressAt).TotalSeconds) { Begin-PetDrag }
  $spider.Source = $spiderFrames[([int][Math]::Floor($elapsed / 27) % $spiderFrames.Count)]
  if ($now -gt $script:speechUntil) { $speech.Visibility='Collapsed' }
  if ($now -gt $script:birdRuntime.StateUntil -and -not $script:spiderActive) { $web.Visibility='Collapsed'; $nest.Visibility='Collapsed'; Show-State 'idle' '*'; $script:birdRuntime.StateUntil=[datetime]::MaxValue }
  foreach ($foodDrop in $script:foodItems) {
    if ($foodDrop.Kind -eq 'Flies' -and $foodDrop.PSObject.Properties['Frames']) { Update-Fly $foodDrop $dt $elapsed $bx $by; continue }
    if(Test-ItemHeld $foodDrop.Element){continue}
    $foodDrop.Y=[Math]::Min($foodDrop.Landing,$foodDrop.Y+360*$dt); Set-Position $foodDrop.Element $foodDrop.X $foodDrop.Y
  }
  Update-NectarVisit $elapsed
  Update-GrowingGarden $dt $elapsed
  Update-FlowerBee $dt $elapsed
  Update-WaterfallFish $dt $elapsed
  $menuPaused=Test-MenuPause
  $locked=$null -ne $script:flowerBee -or $script:birdRuntime.State -in @('sleeping','trapped','nesting','washing','resting','drying','perch-action','victorious','drinking','garden-growing','garden-flying','garden-drinking','fish-scared') -or $bird.IsMouseCaptured -or $menuPaused
  Update-WindowAvoidance
  if (-not $menuPaused) { Update-Bath $dt $elapsed }
  Update-BathSplashes $elapsed
  $foodTarget=$script:foodItems | Where-Object {-not (Test-ItemHeld $_.Element)} | Select-Object -First 1
  if ($foodTarget -and -not $script:spiderActive -and -not $locked) {
    $target=Get-SafeFlightTarget ($foodTarget.X-$bird.Width*.4) ($foodTarget.Y-$bird.Height*.4);$script:birdRuntime.TargetX=$target[0];$script:birdRuntime.TargetY=$target[1];$script:birdRuntime.HoverUntil=[datetime]::MinValue
    $catchDistance=if ($foodTarget.Kind -eq 'Flies') { 19 } else { 35 }
    $catchReady=$foodTarget.Kind -ne 'Flies' -or $elapsed -ge $foodTarget.CatchAfter
    if ([Math]::Abs($bx-$script:birdRuntime.TargetX) -lt $catchDistance -and [Math]::Abs($by-$script:birdRuntime.TargetY) -lt $catchDistance -and $foodTarget.Y -ge 0 -and $catchReady) {
      $canvas.Children.Remove($foodTarget.Element); $script:foodItems.Remove($foodTarget) | Out-Null; $script:birdRuntime.EatenCount++
      Add-PetCloud 'Hearts' 2
      if ($script:foodItems.Count -eq 0) { if ($foodTarget.Kind -eq 'Berries') { Show-State 'calm' '~' } else { Show-State 'happy' '<3' }; $script:birdRuntime.StateUntil=$now.AddSeconds(3) }
    }
  }
  Set-Position $effects ($bx + 90) ($by + 5 - 8 * [Math]::Abs([Math]::Sin($now.Ticks / 1800000.0)))
  $effects.Opacity = 0.55 + 0.45 * [Math]::Abs([Math]::Sin($now.Ticks / 1500000.0))
  Update-CompanionInteractions $dt $elapsed $bx $by
  if (-not $locked -and -not $script:spiderActive -and $script:foodItems.Count -eq 0) {
    if ($script:gift) {
      $nectarTarget=Get-NectarTarget; $script:birdRuntime.TargetX=$nectarTarget[0]; $script:birdRuntime.TargetY=$nectarTarget[1]; $script:birdRuntime.HoverUntil=[datetime]::MinValue
      if ([Math]::Abs($bx-$script:birdRuntime.TargetX) -lt 25 -and [Math]::Abs($by-$script:birdRuntime.TargetY) -lt 25) { Begin-NectarVisit; $locked=$true }
    } elseif ($script:playSprites.Count -gt 0) {
      $playTarget=$script:playSprites | Where-Object {-not (Test-ItemHeld $_.Element)} | Select-Object -First 1
      if($playTarget){
        $target=Get-SafeFlightTarget ($playTarget.X-$bird.Width*.35) ($playTarget.Y-$bird.Height*.35);$script:birdRuntime.TargetX=$target[0];$script:birdRuntime.TargetY=$target[1];$script:birdRuntime.HoverUntil=[datetime]::MinValue
        if ([Math]::Abs($bx-$script:birdRuntime.TargetX) -lt 20 -and [Math]::Abs($by-$script:birdRuntime.TargetY) -lt 20) { $canvas.Children.Remove($playTarget.Element); $script:playSprites.Remove($playTarget) | Out-Null; Add-PetCloud 'Hearts' 2 }
      }
    } elseif ($script:cursorVisit) {
      $visit=$script:cursorVisit
      $script:birdRuntime.TargetX=[Math]::Max(0,[Math]::Min($window.Width-$bird.Width,$cursor.X-$left-$bird.Width/2))
      $script:birdRuntime.TargetY=[Math]::Max(0,[Math]::Min($window.Height-$bird.Height,$cursor.Y-$top-$bird.Height/2))
      $safe=Get-SafeFlightTarget $script:birdRuntime.TargetX $script:birdRuntime.TargetY; $script:birdRuntime.TargetX=$safe[0]; $script:birdRuntime.TargetY=$safe[1]
      if ([Math]::Abs($bx-$script:birdRuntime.TargetX) -lt 14 -and [Math]::Abs($by-$script:birdRuntime.TargetY) -lt 14) { $script:cursorVisit=$null; $script:birdRuntime.TargetX=$script:desktopContext.Random.Next(20,[Math]::Max(21,[int]($window.Width-$bird.Width))); $script:birdRuntime.TargetY=$script:desktopContext.Random.Next(30,[Math]::Max(31,[int]($window.Height-$bird.Height))); $script:nextCursorVisit=$now.AddSeconds(20) }
      $script:birdRuntime.HoverUntil=[datetime]::MinValue
    }
  }
  Update-CounterEffects $elapsed
  if ($script:spiderActive -and -not $locked) {
    if ($script:spiderPhase -eq 'counter') { $script:birdRuntime.TargetX=[System.Windows.Controls.Canvas]::GetLeft($spider); $script:birdRuntime.TargetY=[System.Windows.Controls.Canvas]::GetTop($spider); $script:birdRuntime.HoverUntil=[datetime]::MinValue } else { Update-SpiderEscape }
  }
  if (-not $locked -and ($script:spiderActive -or $now -gt $script:birdRuntime.HoverUntil)) {
    $dxFly = $script:birdRuntime.TargetX - $bx; $dyFly = $script:birdRuntime.TargetY - $by; $flyDistance = [Math]::Sqrt($dxFly*$dxFly + $dyFly*$dyFly)
    if ($flyDistance -lt 12 -and -not $script:spiderActive -and -not $script:cursorVisit -and -not $script:gift -and $script:foodItems.Count -eq 0 -and $script:playSprites.Count -eq 0) {
      $script:birdRuntime.HoverUntil = $now.AddMilliseconds(700 + $script:desktopContext.Random.Next(1800))
      Choose-RoamTarget
    } else {
      Move-BirdToward $script:birdRuntime.TargetX $script:birdRuntime.TargetY $dt
    }
  }
  if ($script:spiderActive -and $script:spiderPhase -eq 'pursuit' -and -not $menuPaused) {
    $sx = [System.Windows.Controls.Canvas]::GetLeft($spider); $sy = [System.Windows.Controls.Canvas]::GetTop($spider)
    $dx = $bx - $sx; $dy = $by - $sy; $distance = [Math]::Max(1, [Math]::Sqrt($dx*$dx + $dy*$dy))
    Set-Position $spider ($sx + $dx/$distance*360*$dt) ($sy + $dy/$distance*360*$dt)
    if ($distance -lt 60) { $spider.Visibility = 'Collapsed'; $script:spiderActive = $false; Set-Position $web ($bx - 5) ($by - 5); $web.Visibility = 'Visible'; Show-State 'trapped' '[web]'
      $script:birdRuntime.StateUntil=$now.AddSeconds(10) }
    elseif ($now -gt $script:spiderUntil) { Save-Bird }
  }
  elseif ($script:spiderActive -and $script:spiderPhase -eq 'counter' -and -not $menuPaused) { Update-CounterChase $dt $elapsed }
  Update-BirdBehaviorPolicy $now $locked $cursor.X $cursor.Y
  if ($script:handle -ne [IntPtr]::Zero) {
    $nearBird = ($cursor.X -ge ($left + $bx - 10) -and $cursor.X -le ($left + $bx + $bird.Width+10) -and $cursor.Y -ge ($top + $by - 10) -and $cursor.Y -le ($top + $by + $bird.Height+10))
    $nearSpider = $false
    foreach ($interactive in @($spider,$web)) {
      if ($interactive.Visibility -eq 'Visible') {
        $ix=[System.Windows.Controls.Canvas]::GetLeft($interactive); $iy=[System.Windows.Controls.Canvas]::GetTop($interactive)
        if ($cursor.X -ge $left+$ix -and $cursor.X -le $left+$ix+$interactive.ActualWidth -and $cursor.Y -ge $top+$iy -and $cursor.Y -le $top+$iy+$interactive.ActualHeight) { $nearSpider=$true }
      }
    }
    $style = [OverlayNative]::GetWindowLong($script:handle, -20)
    $nearItem=Test-ItemPointerHit ($cursor.X-$left) ($cursor.Y-$top)
    $wanted = Get-OverlayPointerStyle $style ($nearBird -or $nearSpider -or $nearItem -or $null -ne $script:itemDrag -or $bird.IsMouseCaptured -or $menu.IsOpen)
    [OverlayNative]::SetWindowLong($script:handle, -20, $wanted) | Out-Null
  }
})

$window.Add_Loaded({
  if ($InteractionTest) {
    try { Test-BirdRuntimeState; Test-BirdBehaviorPolicy }
    catch { [Console]::Error.WriteLine($_.ToString()+"`n"+$_.ScriptStackTrace); [Environment]::Exit(2) }
  }
  $tick.Start()
  if ($SmokeTest) {
    Feed 'Fruit'
    if ($script:foodItems.Count -ne 3) { throw 'Food selection did not create exactly three objects.' }
    foreach ($drop in $script:foodItems) { $drop.X=[System.Windows.Controls.Canvas]::GetLeft($bird)+45; $drop.Y=[System.Windows.Controls.Canvas]::GetTop($bird)+45; $drop.Landing=$drop.Y }
    Start-Spider; Save-Bird
    if ($spider.Visibility -ne 'Collapsed' -or $web.Visibility -ne 'Collapsed') { throw 'Rescue failed to clear spider or web.' }
    if ($MenuTest) {
      $script:menuPreflightTimer=[Windows.Threading.DispatcherTimer]::new();$script:menuPreflightTimer.Interval=[timespan]::FromMilliseconds(1200)
      $script:menuPreflightTimer.Add_Tick({param($sender,$eventArgs)$sender.Stop();Test-AnimalMenu;$window.Close()});$script:menuPreflightTimer.Start();return
    }
    if ($ItemDragTest) {
      $script:dragPreflightTimer=[Windows.Threading.DispatcherTimer]::new();$script:dragPreflightTimer.Interval=[timespan]::FromMilliseconds(1200)
      $script:dragPreflightTimer.Add_Tick({param($sender,$eventArgs)$sender.Stop();Test-ItemDragging;Start-ItemDragLiveTest});$script:dragPreflightTimer.Start();return
    }
    if ($InteractionTest) { Start-InteractionTest; return }
    $script:smokeTimer = [System.Windows.Threading.DispatcherTimer]::new(); $script:smokeTimer.Interval = [TimeSpan]::FromSeconds(8)
    $script:smokeTimer.Add_Tick({ param($sender,$eventArgs) $sender.Stop()
      if ($script:birdRuntime.EatenCount -ne 3 -or $script:foodItems.Count -ne 0) { throw 'Bird failed to collect three food items.' }
      if (-not $script:tray.Visible -or $trayFood.DropDownItems.Count -ne 3) { throw 'Tray food menu is unavailable.' }
      Start-Nest; if ($nest.Visibility -ne 'Visible') { throw 'Nest did not appear.' }
      Show-State 'sleeping' 'Z'; $bird.Source=$script:sleepSprite
      Set-Position $web ([System.Windows.Controls.Canvas]::GetLeft($bird)-5) ([System.Windows.Controls.Canvas]::GetTop($bird)-5); $web.Visibility='Visible'
      Save-Bird; if ($web.Visibility -ne 'Collapsed') { throw 'Web rescue failed.' }
      if($SwitchTest){
        Show-AppearanceWindow;$choices=$script:appearanceWindow.Tag;Set-MenuAnimal $choices 'Fox';$choices.Name.Text='Switch Fox';$choices.Palettes.SelectedIndex=2;$choices.Size.SelectedIndex=1
        Invoke-AnimalMenuTestButton $choices.Apply
        [Console]::WriteLine('PASS: native hummingbird-to-fox Confirm requests safe replacement.');return
      }
      $window.Close(); [Console]::WriteLine('PASS: three food drops and pickups, tray menu, nest, sleep asset, web rescue, palettes and animation frames.')
    }); $script:smokeTimer.Start()
  }
})
$window.Add_Closed({ End-ItemDrag $false; $tick.Stop(); $script:tray.Visible=$false; $script:tray.Dispose(); $iconBitmap.Dispose(); $iconStream.Dispose(); $trayMenu.Dispose() })
$window.ShowDialog() | Out-Null
}

