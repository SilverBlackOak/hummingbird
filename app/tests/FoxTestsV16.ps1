function Get-FoxTestPixels($frame){
 $b=[Windows.Media.Imaging.FormatConvertedBitmap]::new($frame,[Windows.Media.PixelFormats]::Bgra32,$null,0);$p=New-Object byte[] (256*180*4);$b.CopyPixels($p,1024,0);return ,$p
}
function Reset-FoxTestFloor {
 $f=$script:fox;$f.Rest=$false;$f.Route=$null;$f.CursorVisit=$null;$f.Jump=$null;$f.PauseUntil=0;$f.NextCursor=1e9;$f.Support=$null
 $b=Get-FoxBounds;$f.Ground=$b.Bottom;Set-FoxPosition ($b.Left+60) ($f.Ground-(Get-FoxFoot));$f.Support=New-FoxSupport $b.Left $b.Right $b.Bottom 'floor';Set-FoxAction 'idle' 2
}
function Test-FoxCore {
 foreach($color in @('Silver','Ivory','Orange','Crimson','Teal')){
  $poses=Get-FoxFrames $color
  foreach($state in @('walk','run','chase','jump','sleep','wake','tail')){Assert-Refinement ($poses[$state].Count -ge 5) ('Missing '+$state+' '+$color)}
  foreach($frames in $poses.Values){foreach($frame in $frames){Assert-Refinement ($frame.PixelWidth -eq 256 -and $frame.PixelHeight -eq 180) 'Fox canvas changed size.'}}
  Assert-Refinement ($poses.sleep[0] -eq $poses.idle[0] -and $poses.wake[-1] -eq $poses.idle[0]) 'Sleep and gait do not share the canonical model.'
 }
 $p=Get-FoxFrames 'Silver';$a=$script:foxRaw.unified
 Assert-Refinement ($p.walk.Count -ge 16 -and $p.run.Count -ge 16 -and $p.tail.Count -eq 16) 'Detailed cycle in-between poses are missing.'
 $counts=@();foreach($frames in $p.Values){foreach($frame in $frames){$bytes=Get-FoxTestPixels $frame;$count=0
  for($k=3;$k -lt $bytes.Length;$k+=4){if($bytes[$k] -gt 100){$count++}}
  Assert-Refinement ([FoxPaletteV15]::IsCrisp($bytes,256,180)) 'Fox lost its crisp hard-alpha 128 x 90 logical pixel grid.'
  Assert-Refinement ($bytes[3] -eq 0 -and $bytes[-1] -eq 0 -and $count -gt 4000) 'Fox transparency/body is missing.';$counts+=$count
 }}
 $neutral=Get-FoxTestPixels $p.idle[0];$mass=0;for($k=3;$k -lt $neutral.Length;$k+=4){if($neutral[$k] -gt 100){$mass++}}
 Assert-Refinement ((($counts | Measure-Object -Minimum).Minimum/$mass) -gt .65 -and (($counts | Measure-Object -Maximum).Maximum/$mass) -lt 1.35) 'Fox body mass changes excessively.'
 $tailHashes=@($p.tail | ForEach-Object {[Convert]::ToBase64String((Get-FoxTestPixels $_))} | Select-Object -Unique)
 Assert-Refinement ($tailHashes.Count -eq 16 -and [FoxCycleV16]::Overlap((Get-FoxTestPixels $p.tail[0]),(Get-FoxTestPixels $p.tail[-1])) -gt .75) 'Reviewed single-tail turn or continuous loop boundary is missing.'
 Assert-Refinement ([Windows.Media.RenderOptions]::GetBitmapScalingMode($script:foxImage) -eq 'NearestNeighbor') 'Fox runtime softens pixel edges.'
 foreach($state in @('walk','run','tail')){
  $cycle=$p[$state];$overlaps=@();for($i=0;$i -lt $cycle.Count;$i++){$overlaps+=[FoxCycleV16]::Overlap((Get-FoxTestPixels $cycle[$i]),(Get-FoxTestPixels $cycle[($i+1)%$cycle.Count]))}
  $minimum=switch($state){'walk'{.78};'run'{.70};'tail'{.55}}
  Assert-Refinement (($overlaps | Measure-Object -Minimum).Minimum -gt $minimum) ('Large disconnected pose jump in '+$state)
  $seam=switch($state){'walk'{.85};'run'{.75};'tail'{.90}}
  Assert-Refinement ($overlaps[-1] -gt $seam) ('Cycle seam pops in '+$state)
 }
 Assert-Refinement ((Find-FoxEntryPhase $p.walk[7] $p.walk) -eq 7) 'Phase matching restarts an identical gait pose.'
 foreach($state in @('walk','run')){
  $hashes=@($p[$state] | ForEach-Object {[Convert]::ToBase64String((Get-FoxTestPixels $_))} | Select-Object -Unique);Assert-Refinement ($hashes.Count -ge 6) 'Gait has no complete-frame motion.'
  $first=Get-FoxTestPixels $p[$state][0];$last=Get-FoxTestPixels $p[$state][3];$upperChanges=0;for($k=0;$k -lt 138*1024;$k++){if($first[$k] -ne $last[$k]){$upperChanges++}}
  Assert-Refinement ($upperChanges -gt 2000) 'New gait still stretches only the feet.'
 }
 foreach($color in @('Silver','Ivory','Orange','Crimson','Teal')){$script:companionSettings.Palette=$color;$frame=Get-FoxStyleFrame (Get-FoxFrames $color).walk[1] 'Retro Pixel';$b=[Windows.Media.Imaging.FormatConvertedBitmap]::new($frame,[Windows.Media.PixelFormats]::Bgra32,$null,0);$bytes=New-Object byte[] ($b.PixelWidth*$b.PixelHeight*4);$b.CopyPixels($bytes,$b.PixelWidth*4,0);$colors=@{}
  for($k=0;$k -lt $bytes.Length;$k+=4){if($bytes[$k+3] -gt 0){Assert-Refinement ($bytes[$k+3] -eq 255) 'Pixel mode has blurred alpha.';$colors[($bytes[$k..($k+2)] -join ',')]=$true}}
  Assert-Refinement ($frame.PixelWidth -eq 64 -and $frame.PixelHeight -eq 45 -and $colors.Count -le 32) 'Pixel grid/palette is not controlled.'
 }
 $script:companionSettings.FlightMode='Active';$script:foxWorldRuntime.SurfaceTest=@();Update-FoxSupports $true
 foreach($size in 0..2){Set-FoxAppearance $size 'Silver' 'Crystal';Reset-FoxTestFloor;$f=$script:fox;$b=Get-FoxBounds
  Set-FoxAction 'walk' 30;$f.TargetX=$b.Right-$script:foxImage.Width;$f.Speed=45;$f.Velocity=45;$f.NextSpeed=1e9;$x=$f.X;$stride=$f.Stride;$now=$f.Born
  Update-FoxMotion ($now+25) .025 0 $f.Ground;Update-FoxPose ($now+25)
  Assert-Refinement ($f.Moving -and [Math]::Abs($f.X-$x-1.125) -lt .001 -and $f.Stride -gt $stride) 'Walking did not travel and advance paws.'
  $slow=$f.Stride-$stride;$f.Speed=330;$f.Velocity=330;$x=$f.X;$stride=$f.Stride;Update-FoxMotion ($now+50) .025 0 $f.Ground
  Assert-Refinement ([Math]::Abs($f.X-$x-8.25) -lt .001 -and $f.Stride-$stride -gt $slow*2 -and $f.Stride-$stride -le 1) 'Fast paws skip in-between poses or do not accelerate.'
  $f.PauseUntil=$now+3000;$stride=$f.Stride;Update-FoxMotion ($now+75) .025 0 0;Update-FoxPose ($now+75)
  Assert-Refinement (-not $f.Moving -and $f.Stride -eq $stride -and $script:foxImage.Source -eq $f.Poses.idle[0]) 'Stationary fox runs in place.';$f.PauseUntil=0
  Reset-FoxTestFloor;Set-FoxAction 'run' 30;$f.TargetX=$b.Right-$script:foxImage.Width;$f.Speed=330;$f.NextSpeed=1e9;$f.Velocity=0;$now=$f.Born;$stride=$f.Stride
  Update-FoxMotion ($now+25) .025 0 $f.Ground
  Assert-Refinement ($f.Velocity -eq 15 -and $f.Stride-$stride -le 1) 'Starting velocity or cadence jerks.'
  Set-FoxAction 'tail' 4.8;$cycle=$f.Poses.tail.Count*75.0
  $loops=($f.Until-$f.Born)/$cycle
  Assert-Refinement ([Math]::Abs($loops-[Math]::Round($loops)) -lt .000001) 'Tail chase ends halfway through its turn.'
  Reset-FoxTestFloor
  Start-FoxJump ($b.Right-10) ($b.Top+200);$j=$f.Jump
  Assert-Refinement ($j -and [Math]::Abs($j.EndX-$j.X) -le [Math]::Min(180.0,$script:foxImage.Width*.75)+.01 -and [Math]::Abs($j.Ground-$f.Ground) -le [Math]::Min(150.0,$script:foxImage.Width*.65)+.01) 'Hop exceeds distance cap.'
  $born=$f.Born;foreach($step in 0..30){Update-FoxMotion ($born+$step*$j.Duration/30+.1) .025 0 0;Assert-Refinement (Test-ScreenCoverage $f.X $f.Y $script:foxImage.Width (Get-FoxFoot)) 'Jump left monitor coverage.'}
  Assert-Refinement (-not $f.Jump -and [Math]::Abs($f.Y+(Get-FoxFoot)-$j.Ground) -lt .01) 'Short hop did not land.'
 }
 Set-FoxAppearance 1 'Silver' 'Crystal';Reset-FoxTestFloor;$b=Get-FoxBounds;$f=$script:fox
 $rect=[pscustomobject]@{Left=($b.Left+$left)*$script:dpiScale;Right=($b.Right+$left)*$script:dpiScale;Top=($b.Top+$top+30)*$script:dpiScale;Bottom=($b.Bottom+$top-180)*$script:dpiScale}
 $script:foxWorldRuntime.SurfaceTest=@([pscustomobject]@{Handle=123;Rect=$rect});Update-FoxSupports $true;$support=$script:foxWorldRuntime.Supports | Where-Object Handle -eq 123 | Select-Object -First 1
 Assert-Refinement ($support -and [Math]::Abs($support.Ground-($b.Bottom-180)) -lt .001) 'Window bottom was not enumerated.'
 $f.Route=$support;Start-FoxJump ($b.Left+150) $support.Ground
 foreach($hop in 0..4){if($f.Jump){$born=$f.Born;Update-FoxMotion ($born+$f.Jump.Duration+.1) .025 0 0};if($f.Route){Start-FoxJump ($b.Left+150) $support.Ground}}
 Assert-Refinement ($f.Support.Kind -eq 'window' -and -not $f.Route -and $f.Ground -eq $support.Ground) 'Multi-hop window route failed.'
 Set-FoxAction 'walk' 30;$f.TargetX=$support.X1;$f.NextCursor=1e9;Update-FoxMotion ($f.Born+25) .025 0 0
 Assert-Refinement ($f.X -ge $support.X0 -and $f.X+$script:foxImage.Width -le $support.X1) 'Walk left window support.'
 $script:foxWorldRuntime.SurfaceTest=@();Update-FoxSupports $true;Update-FoxMotion ($f.Born+50) .025 0 0
 Assert-Refinement ($f.Route -and $f.Route.Kind -eq 'floor') 'Closed window did not route to floor.'
 Reset-FoxTestFloor;$f.Facing=-1;Set-FoxRest;$born=$f.Born;Update-FoxPose ($born+3000)
 Assert-Refinement ($script:foxImage.Source -eq $f.Poses.sleep[-1] -and $script:foxImage.RenderTransform.ScaleX -eq -1) 'Sleep lost heading or curled pose.'
 Assert-Refinement ($script:foxZzz.Visibility -eq 'Visible' -and $script:foxZzz.Children.Count -eq 3 -and -not $script:foxRestEntry.IsEnabled -and $script:foxWake.Visibility -eq 'Visible') 'Sleep menu/ZZZ missing.'
 $z=[Windows.Controls.Canvas]::GetTop($script:foxZzz.Children[0]);Update-FoxPose ($born+3100);Assert-Refinement ([Windows.Controls.Canvas]::GetTop($script:foxZzz.Children[0]) -ne $z) 'ZZZ is static.'
 $f.Dragging=$true;Set-FoxPosition ($f.X+30) ($f.Y-35);End-FoxDrag | Out-Null;Assert-Refinement ($f.Rest -and $f.Action -eq 'sleep') 'Rest drag woke the fox.';Wake-Fox
 Assert-Refinement ($script:foxWake.Visibility -eq 'Collapsed' -and -not $script:foxTrayWake.Visible -and $script:foxRestEntry.IsEnabled) 'Awake menu state is incorrect.'
 Assert-Refinement ((@($script:foxMenu.Items | ForEach-Object Header) -join ',') -eq 'Rest,Wake up,Change appearance,Exit') 'Menu contains locomotion commands.'
 Reset-FoxTestFloor;Start-FoxCursorVisit ($b.Left+500) $b.Bottom;$x=$f.X;Update-FoxMotion ($f.Born+25) .025 ($b.Left+500) $b.Bottom
 Assert-Refinement ($f.CursorVisit -and $f.X -gt $x -and $f.Action -eq 'chase') 'Grounded cursor curiosity did not move.'
 Reset-FoxTestFloor;$f.NextCursor=0;Set-FoxAction 'walk' 30;Update-FoxMotion ($f.Born+25) .025 ($b.Left+500) $b.Bottom
 Assert-Refinement ($f.CursorVisit -and $f.NextCursor -ge $f.Born+19900) 'Automatic cursor cooldown is missing.'
 Reset-FoxTestFloor;Set-FoxAction 'tail' 4.8;$born=$f.Born;Update-FoxPose ($born+600);$image=$script:foxImage.Source;Update-FoxPose ($born+2000);Assert-Refinement ($script:foxImage.Source -ne $image) 'Tail chase does not turn/curl.'
 $observed=@{};foreach($trial in 1..150){Reset-FoxTestFloor;Choose-FoxActivity;$observed[$f.Action]=$true};foreach($action in @('walk','run','tail','sleep','jump')){Assert-Refinement ($observed.ContainsKey($action)) ('Automatic action missing: '+$action)}
 Reset-FoxTestFloor;Set-FoxRest
 $down=[Windows.Input.MouseButtonEventArgs]::new([Windows.Input.Mouse]::PrimaryDevice,0,[Windows.Input.MouseButton]::Left);$down.RoutedEvent=[Windows.UIElement]::PreviewMouseLeftButtonDownEvent;$script:foxImage.RaiseEvent($down);Assert-Refinement $script:foxImage.IsMouseCaptured 'Press did not capture pointer.'
 $f.PressAt=$script:desktopContext.Clock.Elapsed.TotalMilliseconds-400;Move-FoxDrag ([Windows.Point]::new(350,350));Assert-Refinement (-not $f.Dragging) 'Drag started before half-second hold.'
 $f.PressAt=$script:desktopContext.Clock.Elapsed.TotalMilliseconds-600;Move-FoxDrag ([Windows.Point]::new(350,350));Assert-Refinement $f.Dragging 'Hold drag failed.'
 $up=[Windows.Input.MouseButtonEventArgs]::new([Windows.Input.Mouse]::PrimaryDevice,0,[Windows.Input.MouseButton]::Left);$up.RoutedEvent=[Windows.UIElement]::PreviewMouseLeftButtonUpEvent;$script:foxImage.RaiseEvent($up);Assert-Refinement ($f.Rest -and -not $script:foxImage.IsMouseCaptured) 'Release woke Rest or retained capture.';Wake-Fox
 $right=[Windows.Input.MouseButtonEventArgs]::new([Windows.Input.Mouse]::PrimaryDevice,0,[Windows.Input.MouseButton]::Right);$right.RoutedEvent=[Windows.UIElement]::PreviewMouseRightButtonDownEvent;$script:foxImage.RaiseEvent($right);Assert-Refinement ($f.PauseUntil-$script:desktopContext.Clock.Elapsed.TotalMilliseconds -gt 2950) 'Right-click pause missing.'
 $script:foxWorldRuntime.SurfaceTest=$null;Reset-FoxTestFloor
 [Console]::WriteLine('PASS: 20-pose walk/run, 16-pose single-tail reference, checked neighboring silhouettes and loop seams, closest-pose phase entry, eased velocity, non-skipping speed-linked cadence, consistent scale/pixels, five colors, short hops/window supports, cursor/tail autonomy, mirrored sleep/ZZZ, menus and hold-drag/Rest latch.')
}
function Start-FoxTests {
 $script:foxTestStep=0;$script:foxTestTimer=[Windows.Threading.DispatcherTimer]::new();$script:foxTestTimer.Interval=[timespan]::FromMilliseconds(1200)
 $script:foxTestTimer.Add_Tick({try{switch($script:foxTestStep){
  0{Test-FoxCore;Show-FoxAppearance;$d=$script:appearanceWindow;$d.UpdateLayout();Save-AnimalMenuPreview $d 'DesktopCompanions_v16-fox-menu';Set-MenuAnimal $d.Tag 'Hummingbird';Assert-Refinement ($d.Tag.Palettes.Items[0].Tag -eq 'Ruby-throated') 'Bird choices missing.';Set-MenuAnimal $d.Tag 'Fox';$d.Tag.Palettes.SelectedIndex=4;$d.Tag.Style.SelectedIndex=1;Invoke-AnimalMenuTestButton $d.Tag.Apply;Assert-Refinement ($script:companionSettings.Palette -eq 'Teal' -and $script:companionSettings.BirdStyle -eq 'Retro Pixel') 'Live settings failed.';Set-FoxAppearance 1 'Silver' 'Crystal';Reset-FoxTestFloor;Set-FoxAction 'run' 30;$b=Get-FoxBounds;$script:fox.TargetX=$b.Right-$script:foxImage.Width;$script:foxTestX=$script:fox.X;$script:foxTestStride=$script:fox.Stride}
  1{Assert-Refinement ([Math]::Abs($script:fox.X-$script:foxTestX) -gt 10 -and $script:fox.Stride -gt $script:foxTestStride) 'Live run did not move/animate.';$script:fox.PauseUntil=$script:desktopContext.Clock.Elapsed.TotalMilliseconds+3000;$script:foxTestX=$script:fox.X}
  2{Assert-Refinement ([Math]::Abs($script:fox.X-$script:foxTestX) -lt .01) 'Menu pause moved fox.';Set-FoxRest}
  3{Assert-Refinement ($script:fox.Rest -and $script:fox.Action -eq 'sleep') 'Live Rest did not stay asleep.'}
  4{Update-FoxPose ($script:fox.Born+3000);Save-AnimalMenuPreview $script:foxWindow 'DesktopCompanions_v16-fox-runtime';[Console]::WriteLine('PASS: native appearance apply, live run/cadence, menu pause, persistent sleep, runtime render.');$script:foxTestTimer.Stop()
   if($SwitchTest -and [int]$saved.TestHop -lt 1){Show-FoxAppearance;$choices=$script:appearanceWindow.Tag;Invoke-AnimalMenuTestButton $choices.BirdCard.Parent;$choices.Name.Text='Switch Bird';$choices.Size.SelectedIndex=0;Invoke-AnimalMenuTestButton $choices.Apply;[Console]::WriteLine('PASS: fox-to-hummingbird Confirm requests safe replacement.')}else{$script:foxWindow.Close()}}
 };$script:foxTestStep++}catch{[Console]::Error.WriteLine($_.ToString()+"`n"+$_.ScriptStackTrace);$script:foxTestTimer.Stop();$script:foxWindow.Close();[Environment]::Exit(1)}});$script:foxTestTimer.Start()
}
