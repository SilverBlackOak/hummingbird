# Native appearance/switch/Rest driver; no rejected rig tests.
. (Join-Path $script:root 'tests/FoxTestsV16.ps1')
function Test-FoxCore {
 foreach($color in @('Silver','Ivory','Orange','Crimson','Teal')){
  $poses=Get-FoxFrames $color
  Assert-Refinement ($poses.walk.Count -eq 6 -and $poses.run.Count -eq 10 -and $poses.tail.Count -eq 12) 'Complete-frame cycles missing.'
  foreach($frames in $poses.Values){foreach($frame in $frames){
   $bytes=Get-FoxTestPixels $frame
   Assert-Refinement ($frame.PixelWidth -eq 256 -and $frame.PixelHeight -eq 180 -and [FoxPaletteV15]::IsCrisp($bytes,256,180)) 'Pixel canvas changed.'
   Assert-Refinement ($bytes[3] -eq 0 -and $bytes[-1] -eq 0) 'Opaque atlas background.'
  }}
  Assert-Refinement ($poses.sleep[0] -eq $poses.idle[0] -and $poses.wake[-1] -eq $poses.idle[0]) 'Sleep endpoints differ.'
 }
 $p=Get-FoxFrames 'Silver'
 foreach($state in @('walk','run','tail')){
  $unique=@($p[$state] | ForEach-Object {[Convert]::ToBase64String((Get-FoxTestPixels $_))} | Select-Object -Unique)
  Assert-Refinement ($unique.Count -ge 5) ('Static cycle: '+$state)
 }
 $script:companionSettings.FlightMode='Active';$script:foxWorldRuntime.SurfaceTest=@();Update-FoxSupports $true
 foreach($size in 0..2){
  Set-FoxAppearance $size 'Silver' 'Crystal';Reset-FoxTestFloor;$f=$script:fox;$b=Get-FoxBounds
  Set-FoxAction 'walk' 30;$f.TargetX=$b.Right-$script:foxImage.Width;$f.Speed=45;$f.Velocity=45;$f.NextSpeed=1e9;$now=$f.Born;$x=$f.X;$stride=$f.Stride
  Update-FoxMotion ($now+25) .025 0 $f.Ground;Update-FoxPose ($now+25)
  Assert-Refinement ($f.Moving -and [Math]::Abs($f.X-$x-1.125) -lt .001 -and $f.Stride -gt $stride) 'Walk does not move.'
  $slow=$f.Stride-$stride;$f.Speed=330;$f.Velocity=330;$stride=$f.Stride
  Update-FoxMotion ($now+50) .025 0 $f.Ground
  Assert-Refinement ($f.Stride-$stride -gt $slow*2) 'Paw cadence does not follow speed.'
  Update-FoxPose ($now+50);$held=$script:foxImage.Source
  $f.PauseUntil=$now+3000;$stride=$f.Stride;Update-FoxMotion ($now+75) .025 0 0;Update-FoxPose ($now+75)
  Assert-Refinement (-not $f.Moving -and $f.Stride -eq $stride -and $script:foxImage.Source -eq $held) 'Stationary fox pedals or swaps its model.'
  Reset-FoxTestFloor;Start-FoxJump ($b.Right-10) ($b.Top+200);$j=$f.Jump
  $jumpLimit=[Math]::Min(180.0,$script:foxImage.Width*.75)+.01
  Assert-Refinement ($j -and [Math]::Abs($j.EndX-$j.X) -le $jumpLimit) ('Long jump returned: '+($j | ConvertTo-Json -Compress)+' limit='+$jumpLimit)
  Update-FoxMotion ($f.Born+$j.Duration+.1) .025 0 0
  Assert-Refinement (-not $f.Jump -and [Math]::Abs($f.Y+(Get-FoxFoot)-$j.Ground) -lt .01) 'Jump failed to land.'
 }
 Set-FoxAppearance 1 'Silver' 'Crystal';Reset-FoxTestFloor;$f=$script:fox;$f.Facing=-1;Set-FoxRest;$born=$f.Born;Update-FoxPose ($born+3000)
 Assert-Refinement ($script:foxImage.RenderTransform.ScaleX -eq -1 -and $script:foxZzz.Visibility -eq 'Visible') 'Mirrored sleep/ZZZ missing.'
 $z=[Windows.Controls.Canvas]::GetTop($script:foxZzz.Children[0]);Update-FoxPose ($born+3100)
 Assert-Refinement ([Windows.Controls.Canvas]::GetTop($script:foxZzz.Children[0]) -ne $z -and -not $script:foxRestEntry.IsEnabled) 'Sleep interaction regressed.'
 $f.Dragging=$true;End-FoxDrag | Out-Null;Assert-Refinement ($f.Rest -and $f.Action -eq 'sleep') 'Drag wakes Rest.';Wake-Fox
 Assert-Refinement ($script:foxWake.Visibility -eq 'Collapsed' -and $script:foxRestEntry.IsEnabled) 'Awake menu incorrect.'
 Assert-Refinement ((@($script:foxMenu.Items | ForEach-Object Header) -join ',') -eq 'Rest,Wake up,Change appearance,Revert to v27,Exit') 'Revert command is missing or movement commands returned.'
 Reset-FoxTestFloor;Set-FoxAction 'tail' 4.8;$born=$f.Born;Update-FoxPose ($born+800);$frame=$f.LastPose;Update-FoxPose ($born+1800)
 Assert-Refinement ($f.LastPose -ne $frame -and [Math]::Abs(($f.Until-$born)/2400-2) -lt .001) 'Tail loop froze or exits mid-turn.'
 $script:foxWorldRuntime.SurfaceTest=$null;Reset-FoxTestFloor
 [Console]::WriteLine('PASS: complete pixel cycles, five colors, distance cadence, no in-place gait, bounded hops, mirrored sleep, animated ZZZ, Rest drag and context menus.')
}
function Start-FoxTests {
 $script:foxTestStep=0;$script:foxTestTimer=[Windows.Threading.DispatcherTimer]::new();$script:foxTestTimer.Interval=[timespan]::FromMilliseconds(1200)
 $script:foxTestTimer.Add_Tick({try{switch($script:foxTestStep){
  0{Test-FoxCore;Show-FoxAppearance;$d=$script:appearanceWindow;$d.UpdateLayout();Save-AnimalMenuPreview $d 'DesktopCompanions_v18-fox-menu';Set-MenuAnimal $d.Tag 'Hummingbird';Assert-Refinement ($d.Tag.Palettes.Items[0].Tag -eq 'Ruby-throated') 'Bird choices missing.';Set-MenuAnimal $d.Tag 'Fox';$d.Tag.Palettes.SelectedIndex=4;$d.Tag.Style.SelectedIndex=1;Invoke-AnimalMenuTestButton $d.Tag.Apply;Assert-Refinement ($script:companionSettings.Palette -eq 'Teal' -and $script:companionSettings.BirdStyle -eq 'Retro Pixel') 'Live settings failed.';Set-FoxAppearance 1 'Silver' 'Crystal';Reset-FoxTestFloor;Set-FoxAction 'run' 30;$b=Get-FoxBounds;$script:fox.TargetX=$b.Right-$script:foxImage.Width;$script:foxTestX=$script:fox.X;$script:foxTestStride=$script:fox.Stride}
  1{Save-AnimalMenuPreview $script:foxWindow 'DesktopCompanions_v18-live-run';Assert-Refinement ([Math]::Abs($script:fox.X-$script:foxTestX) -gt 10 -and $script:fox.Stride -gt $script:foxTestStride) 'Live run did not move/animate.';$script:fox.PauseUntil=$script:desktopContext.Clock.Elapsed.TotalMilliseconds+3000;$script:foxTestX=$script:fox.X}
  2{Assert-Refinement ([Math]::Abs($script:fox.X-$script:foxTestX) -lt .01) 'Menu pause moved fox.';Set-FoxRest}
  3{Assert-Refinement ($script:fox.Rest -and $script:fox.Action -eq 'sleep') 'Live Rest did not stay asleep.'}
  4{Update-FoxPose ($script:fox.Born+3000);Save-AnimalMenuPreview $script:foxWindow 'DesktopCompanions_v18-fox-runtime';[Console]::WriteLine('PASS: native appearance apply, live run/cadence, menu pause, persistent sleep, runtime render.');$script:foxTestTimer.Stop()
   if($SwitchTest -and [int]$saved.TestHop -lt 1){Show-FoxAppearance;$choices=$script:appearanceWindow.Tag;Invoke-AnimalMenuTestButton $choices.BirdCard.Parent;$choices.Name.Text='Switch Bird';$choices.Size.SelectedIndex=0;Invoke-AnimalMenuTestButton $choices.Apply;[Console]::WriteLine('PASS: fox-to-hummingbird Confirm requests safe replacement.')}else{$script:foxWindow.Close()}}
 };$script:foxTestStep++}catch{[Console]::Error.WriteLine($_.ToString()+"`n"+$_.ScriptStackTrace);$script:foxTestTimer.Stop();$script:foxWindow.Close();[Environment]::Exit(1)}});$script:foxTestTimer.Start()
}

