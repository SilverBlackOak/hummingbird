# Fox physics is independent of the hummingbird event engine.
function Get-FoxDisplays {
 return @(foreach($display in [Windows.Forms.Screen]::AllScreens){$b=$display.WorkingArea;[pscustomobject]@{DeviceName=$display.DeviceName;Bounds=[Windows.Rect]::new($b.Left/$script:dpiScale,$b.Top/$script:dpiScale,$b.Width/$script:dpiScale,$b.Height/$script:dpiScale)}})
}

function Get-FoxBounds {
 $center=[Windows.Point]::new($script:fox.X+$script:foxImage.Width/2+$left,$script:fox.Y+$script:foxImage.Height/2+$top)
 $closest=$screens | Sort-Object { $b=$_.Bounds;[Math]::Pow([Math]::Max($b.Left-$center.X,[Math]::Max(0.0,$center.X-$b.Right)),2)+[Math]::Pow([Math]::Max($b.Top-$center.Y,[Math]::Max(0.0,$center.Y-$b.Bottom)),2)} | Select-Object -First 1
 $b=$closest.Bounds;return [Windows.Rect]::new($b.Left-$left,$b.Top-$top,$b.Width,$b.Height)
}


function Test-FoxAllowed([double]$x,[double]$y){
 if($script:companionSettings.FlightMode -eq 'Active'){return $true}
 if($script:foxTestActiveRect){return -not $script:foxTestActiveRect.IntersectsWith([Windows.Rect]::new($x,$y,$script:foxImage.Width,$script:foxImage.Height))}
 $rect=[OverlayNative+RECT]::new();$handle=[OverlayNative]::GetForegroundWindow()
 $isEditor=$script:appearanceWindow -and [Windows.Interop.WindowInteropHelper]::new($script:appearanceWindow).Handle -eq $handle
 if($handle -ne [IntPtr]::Zero -and $handle -ne $script:foxHandle -and -not $isEditor -and -not [OverlayNative]::IsIconic($handle) -and [OverlayNative]::GetWindowRect($handle,[ref]$rect)){
  $script:foxActiveRect=[Windows.Rect]::new($rect.Left/$script:dpiScale-$left,$rect.Top/$script:dpiScale-$top,($rect.Right-$rect.Left)/$script:dpiScale,($rect.Bottom-$rect.Top)/$script:dpiScale)
 }
 $active=$script:foxActiveRect;if(-not $active){return $true}
 return -not $active.IntersectsWith([Windows.Rect]::new($x,$y,$script:foxImage.Width,$script:foxImage.Height))
}




function Invoke-FoxCommand([string]$command){
 switch($command){
  'Rest'{Set-FoxRest}
  'Wake up'{Wake-Fox}
  'Change appearance'{Show-FoxAppearance}
  'Exit'{$script:foxWindow.Close()}
 }
 Update-FoxMenus
}
function Set-FoxAppearanceDesktop([int]$size,[string]$color,[string]$style){
 $script:companionSettings.SizeIndex=$size;$script:companionSettings.Palette=$color;$script:companionSettings.BirdStyle=$style;$script:fox.Poses=Get-FoxFrames $color
 $script:fox.LastPose=$null # Do not freeze a previous coat after changing appearance.
 $width=if($style -eq 'Retro Pixel'){@(128.0,192.0,256.0)[$size]}else{@(150.0,210.0,270.0)[$size]};$fit=($screens | ForEach-Object{[Math]::Min($_.Bounds.Width,$_.Bounds.Height*256/180)} | Measure-Object -Maximum).Maximum
 if($style -eq 'Retro Pixel' -and $fit -ge 64){$fit=[Math]::Floor($fit/64)*64}
 $script:foxImage.Width=[Math]::Min($width,$fit);$script:foxImage.Height=$script:foxImage.Width*180/256
 # Both versions of the new fox are pixel art; never soften its cluster edges.
 [Windows.Media.RenderOptions]::SetBitmapScalingMode($script:foxImage,'NearestNeighbor')
 Set-FoxPosition $script:fox.X ($script:fox.Ground-$script:foxImage.Height*164/180)
 $script:fox.Ground=$script:fox.Y+$script:foxImage.Height*164/180;$script:fox.Jump=$null
 if($script:fox.Action -eq 'jump'){Set-FoxAction 'idle' 2}
 Update-FoxPose $script:desktopContext.Clock.Elapsed.TotalMilliseconds
}
function Show-FoxAppearance {
 if($script:appearanceWindow -and $script:appearanceWindow.IsVisible){$script:appearanceWindow.Activate() | Out-Null;return}
 $dialog=New-AnimalMenu $false $script:companionSettings.PetName $script:companionSettings.SizeIndex $script:companionSettings.Palette $script:companionSettings.FlightMode $script:companionSettings.BirdStyle 0 0 'Fox';$script:appearanceWindow=$dialog
 $dialog.Tag.Apply.Add_Click({param($sender,$eventArgs)$owner=[Windows.Window]::GetWindow($sender);$c=$owner.Tag
  $script:companionSettings.PetName=if([string]::IsNullOrWhiteSpace($c.Name.Text)){'Pip'}else{$c.Name.Text.Trim()}
  if($c.Animal -ne 'Fox'){Request-CompanionSwitch $c;$owner.Close();$script:foxWindow.Close();return}
  $script:companionSettings.FlightMode=Get-MenuValue $c.Mode;Set-FoxAppearance $c.Size.SelectedIndex (Get-MenuValue $c.Palettes) (Get-MenuValue $c.Style)
  $script:foxTray.Text=$script:companionSettings.PetName.Substring(0,[Math]::Min(40,$script:companionSettings.PetName.Length))+' - Desktop Companions';$owner.Close()
 });$dialog.Add_Closed({$script:appearanceWindow=$null});$dialog.Show();$dialog.Activate() | Out-Null
}

function Update-FoxWorld {
 $current=@(Get-FoxDisplays);$signature=($current | ForEach-Object{$_.DeviceName+':'+$_.Bounds.ToString()}) -join '|'
 if($signature -eq $script:fox.ScreenSignature){return}
 $oldLeft=$left;$oldTop=$top;$script:screens=$current
 $script:left=($current.Bounds.Left | Measure-Object -Minimum).Minimum;$script:top=($current.Bounds.Top | Measure-Object -Minimum).Minimum
 $right=($current.Bounds.Right | Measure-Object -Maximum).Maximum;$bottom=($current.Bounds.Bottom | Measure-Object -Maximum).Maximum
 $script:foxWindow.Left=$left;$script:foxWindow.Top=$top;$script:foxWindow.Width=$right-$left;$script:foxWindow.Height=$bottom-$top
 $script:foxActiveRect=$null
 $fit=($current | ForEach-Object{[Math]::Min($_.Bounds.Width,$_.Bounds.Height*256/180)} | Measure-Object -Maximum).Maximum
 $width=if($script:companionSettings.BirdStyle -eq 'Retro Pixel'){@(128.0,192.0,256.0)[$script:companionSettings.SizeIndex]}else{@(150.0,210.0,270.0)[$script:companionSettings.SizeIndex]}
 if($script:companionSettings.BirdStyle -eq 'Retro Pixel' -and $fit -ge 64){$fit=[Math]::Floor($fit/64)*64}
 $script:foxImage.Width=[Math]::Min($width,$fit);$script:foxImage.Height=$script:foxImage.Width*180/256
 Set-FoxPosition ($script:fox.X+$oldLeft-$left) ($script:fox.Y+$oldTop-$top);$script:fox.Ground=$script:fox.Y+$script:foxImage.Height*164/180
 $script:fox.Jump=$null;$script:fox.Support=$null;$script:fox.Route=$null;$script:fox.SupportPoll=0
 if($script:fox.Action -notin @('sleep','wake')){Set-FoxAction 'idle' 2};$script:fox.ScreenSignature=$signature
}



function New-FoxRuntimeState {
 return [pscustomobject]@{
  X=200.0;Y=200.0;Ground=310.0;Facing=1;Action='idle';Born=0.0;Until=0.0;Rest=$false;Dragging=$false;SuppressClick=$false;PressAt=0.0;Offset=[Windows.Point]::new(0,0);PauseUntil=0.0;Jump=$null;TargetX=0.0;TailCenter=0.0;TailGround=0.0;ScreenSignature='';Poses=$null;HeartAt=-10000.0;NextHeart=20000.0;NextScreen=0.0;LastTime=$script:desktopContext.Clock.Elapsed.TotalMilliseconds
  Stride=0.0;TravelSpeed=0.0;Speed=90.0;Velocity=0.0;LastPose=$null;NextSpeed=0.0;NextCursor=20000.0;CursorVisit=$null;Support=$null;Route=$null;Moving=$false;LastMotion=0.0;SupportPoll=0.0;WakeFrom=0
  WalkPhaseV30=0.0;WalkMode='travel';WalkStopPhase=$null;WalkStopX=$null;WalkAfter=$null;WalkHoldUntil=$null;WalkSavedTarget=$null;WalkEntryPhase=$null;WalkEntryUntil=$null;WalkBlockedAt=$null;WalkLand=0.0;WalkDisplayX=$null;WalkRenderedPose=$null
  Grounded=$true;FlightPhase='grounded';VerticalVelocity=0.0;PendingAction=$null;PendingAppearance=$null;LandingUntil=0.0;PreviousAction='idle';DragPressPointer=$null;MotionCorrections=0
  NextRoar=0.0;RoarNextNote=0.0;RoarLastNote=-1;RoarFrame=0
 }
}

function Invoke-FoxRuntime([bool]$test=$false){
 $script:screens=@(Get-FoxDisplays);$script:foxWindow=[Windows.Window]::new();$script:foxWindow.Title='Desktop Companions - '+$script:companionSettings.PetName+' the fox';$script:foxWindow.WindowStyle='None';$script:foxWindow.ResizeMode='NoResize';$script:foxWindow.AllowsTransparency=$true;$script:foxWindow.Background=[Windows.Media.Brushes]::Transparent;$script:foxWindow.Topmost=$true;$script:foxWindow.ShowInTaskbar=$false
 $script:foxCanvas=[Windows.Controls.Canvas]::new();$script:foxWindow.Content=$script:foxCanvas
 $script:foxImage=New-PetImage (Get-FoxFrames $script:companionSettings.Palette).idle[0] 150 (150*180/256);$script:foxImage.IsHitTestVisible=$true;$script:foxImage.Stretch='Uniform';$script:foxImage.RenderTransformOrigin=[Windows.Point]::new(.5,.5);$script:foxImage.Cursor=[Windows.Input.Cursors]::Hand;$script:foxImage.ToolTip='Click for affection. Double-click to Rest. Drag to move, or hold 0.5 seconds. Right-click for actions.';$script:foxCanvas.Children.Add($script:foxImage) | Out-Null
 $script:foxZzz=New-FoxSleepLetters;$script:foxCanvas.Children.Add($script:foxZzz) | Out-Null
 $script:foxHearts=New-RetroText ([string][char]0x2665) 22;$script:foxHearts.Foreground=Get-RetroBrush '#F06788';$script:foxHearts.IsHitTestVisible=$false;$script:foxHearts.Visibility='Collapsed';$script:foxCanvas.Children.Add($script:foxHearts) | Out-Null
 $script:fox=New-FoxRuntimeState
 if($test){Test-FoxRuntimeStateInitialization;Test-FoxBehaviorCommands;Test-FoxCarryRuntimeDefaults;Test-FoxRoarRuntimeDefaults}
 $script:foxHandle=[IntPtr]::Zero;Initialize-FoxAutonomy;Update-FoxWorld;Set-FoxAppearance $script:companionSettings.SizeIndex $script:companionSettings.Palette $script:companionSettings.BirdStyle
 $b=Get-FoxBounds;$ground=(Get-FoxGrounds $b)[2];$script:fox.Ground=$ground;Set-FoxPosition ($b.Left+$b.Width*.45) ($ground-$script:foxImage.Height*164/180);Set-FoxAction 'idle' 2
 $script:foxMenu=[Windows.Controls.ContextMenu]::new();$script:foxMenu.FontSize=11.7;$script:foxImage.ContextMenu=$script:foxMenu
 $script:foxTray=[Windows.Forms.NotifyIcon]::new();$script:foxTray.Icon=[Drawing.Icon]::new((Join-Path $script:root 'assets/DesktopCompanions_v12.ico'));$script:foxTray.Text=$script:companionSettings.PetName.Substring(0,[Math]::Min(40,$script:companionSettings.PetName.Length))+' - Desktop Companions'
 $script:foxTrayMenu=[Windows.Forms.ContextMenuStrip]::new();$script:foxTray.ContextMenuStrip=$script:foxTrayMenu;$script:foxTray.Visible=$true
 $script:foxActionMenus=@();$script:foxTrayActions=@()
 foreach($command in @('Rest','Wake up','Change appearance','Exit')){
  $entry=[Windows.Controls.MenuItem]::new();$entry.Header=$command;$entry.Tag=$command;$entry.Add_Click({param($sender,$eventArgs)Invoke-FoxCommand ([string]$sender.Tag)});$script:foxMenu.Items.Add($entry) | Out-Null
  $trayEntry=[Windows.Forms.ToolStripMenuItem]::new($command);$trayEntry.Tag=$command;$trayEntry.Add_Click({param($sender,$eventArgs)Invoke-FoxCommand ([string]$sender.Tag)});$script:foxTrayMenu.Items.Add($trayEntry) | Out-Null
  if($command -eq 'Wake up'){$script:foxWake=$entry;$script:foxTrayWake=$trayEntry}
  if($command -eq 'Rest'){$script:foxRestEntry=$entry;$script:foxTrayRest=$trayEntry}
  if($command -in @('Walk','Run','Jump','Chase cursor','Chase tail')){$script:foxActionMenus+=,$entry;$script:foxTrayActions+=,$trayEntry}
 }
 Update-FoxMenus
 $script:foxImage.Add_PreviewMouseLeftButtonDown({param($sender,$eventArgs)$script:fox.PressAt=$script:desktopContext.Clock.Elapsed.TotalMilliseconds;$point=Get-FoxDragPointerV42;$script:fox.DragPressPointer=$point;$script:fox.Offset=[Windows.Point]::new($point.X-$script:fox.X,$point.Y-$script:fox.Y);$sender.CaptureMouse() | Out-Null;$eventArgs.Handled=$true
  if($eventArgs.ClickCount -eq 2){$script:fox.SuppressClick=$true;Set-FoxRest}
 })
 $script:foxImage.Add_MouseMove({param($sender,$eventArgs)Move-FoxDrag ($eventArgs.GetPosition($script:foxCanvas))})
 $script:foxImage.Add_PreviewMouseLeftButtonUp({param($sender,$eventArgs)$dragged=End-FoxDrag;if(-not $dragged -and -not $script:fox.SuppressClick){if($script:fox.Action -eq 'sleep'){Wake-Fox}else{$script:fox.HeartAt=$script:desktopContext.Clock.Elapsed.TotalMilliseconds}};$script:fox.SuppressClick=$false;$eventArgs.Handled=$true})
 $script:foxImage.Add_LostMouseCapture({if($script:fox.Dragging){End-FoxDrag | Out-Null}})
 $script:foxImage.Add_PreviewMouseRightButtonDown({$script:fox.PauseUntil=$script:desktopContext.Clock.Elapsed.TotalMilliseconds+3000})
 $script:foxMenu.Add_Opened({$script:fox.PauseUntil=$script:desktopContext.Clock.Elapsed.TotalMilliseconds+3000;Update-FoxMenus})
 $script:foxWindow.Add_SourceInitialized({$script:foxHandle=[Windows.Interop.WindowInteropHelper]::new($script:foxWindow).Handle;$bits=[OverlayNative]::GetWindowLong($script:foxHandle,-20);[OverlayNative]::SetWindowLong($script:foxHandle,-20,($bits -bor 0x80 -bor 0x20)) | Out-Null})
 $script:foxTick=[Windows.Threading.DispatcherTimer]::new();$script:foxTick.Interval=[timespan]::FromMilliseconds(25)
 $script:foxTick.Add_Tick({
  $now=$script:desktopContext.Clock.Elapsed.TotalMilliseconds;$dt=[Math]::Max(.001,[Math]::Min(.05,($now-$script:fox.LastTime)/1000));$script:fox.LastTime=$now
  if($now -ge $script:fox.NextScreen){Update-FoxWorld;$script:fox.NextScreen=$now+1000}
  $cursor=[OverlayNative+POINT]::new();[OverlayNative]::GetCursorPos([ref]$cursor) | Out-Null;$cx=$cursor.X/$script:dpiScale-$left;$cy=$cursor.Y/$script:dpiScale-$top
  if($script:foxImage.IsMouseCaptured){Move-FoxDrag ([Windows.Input.Mouse]::GetPosition($script:foxCanvas))}
  Update-FoxMotion $now $dt $cx $cy;Update-FoxPose $now
  if($now -ge $script:fox.NextHeart -and -not $script:fox.Rest){$script:fox.HeartAt=$now;$script:fox.NextHeart=$now+20000}
  $age=$now-$script:fox.HeartAt;$script:foxHearts.Visibility=if($age -lt 2600){'Visible'}else{'Collapsed'};$script:foxHearts.Opacity=Get-EffectOpacity $age 2600
  [Windows.Controls.Canvas]::SetLeft($script:foxHearts,$script:fox.X+$script:foxImage.Width/2-11);[Windows.Controls.Canvas]::SetTop($script:foxHearts,$script:fox.Y)
  $near=$cx -ge $script:fox.X -and $cx -le $script:fox.X+$script:foxImage.Width -and $cy -ge $script:fox.Y -and $cy -le $script:fox.Y+$script:foxImage.Height
  $bits=[OverlayNative]::GetWindowLong($script:foxHandle,-20);$wanted=Get-OverlayPointerStyle $bits ($near -or $script:foxImage.IsMouseCaptured -or $script:foxMenu.IsOpen);[OverlayNative]::SetWindowLong($script:foxHandle,-20,$wanted) | Out-Null
 })
 $script:foxWindow.Add_Loaded({$script:foxTick.Start();if($script:foxTestMode){Start-FoxTests}})
 $script:foxWindow.Add_Closed({$script:foxTick.Stop();if($script:foxTestTimer){$script:foxTestTimer.Stop()};if($script:appearanceWindow){$script:appearanceWindow.Close()};$script:foxTray.Visible=$false;$script:foxTray.Icon.Dispose();$script:foxTray.Dispose();$script:foxTrayMenu.Dispose()})
 $script:foxTestMode=$test;$script:foxWindow.ShowDialog() | Out-Null
}
function Request-CompanionSwitch($choices){
 $script:nextCompanion=[ordered]@{Animal=$choices.Animal;Name=$choices.Name.Text;Size=$choices.Size.SelectedIndex;Palette=(Get-MenuValue $choices.Palettes);Mode=(Get-MenuValue $choices.Mode);Style=(Get-MenuValue $choices.Style)}
 if($SwitchTest){$script:nextCompanion.TestHop=1+[int]$saved.TestHop}
}
function Save-CompanionSwitch {
 if($script:nextCompanion){$json=$script:nextCompanion | ConvertTo-Json -Compress;[IO.File]::WriteAllText((Join-Path $script:root 'next-companion.json'),$json,[Text.Encoding]::UTF8);exit 42}
}
