. (Join-Path $script:root 'tests/FoxTestsV22Core.ps1')
$script:foxCoreV18=${function:Test-FoxCore}
function Save-FoxDetailPreview($dialog,[string]$name){
 $dialog.UpdateLayout();$bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new([int]$dialog.ActualWidth,[int]$dialog.ActualHeight,96,96,[Windows.Media.PixelFormats]::Pbgra32);$bitmap.Render($dialog)
 $x=[int][Math]::Max(0,$script:fox.X-120);$y=[int][Math]::Max(0,$script:fox.Y-90)
 $w=[int][Math]::Min($bitmap.PixelWidth-$x,$script:foxImage.Width+240);$h=[int][Math]::Min($bitmap.PixelHeight-$y,$script:foxImage.Height+100)
 $crop=[Windows.Media.Imaging.CroppedBitmap]::new($bitmap,[Windows.Int32Rect]::new($x,$y,$w,$h))
 $encoder=[Windows.Media.Imaging.PngBitmapEncoder]::new();$encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($crop));$stream=[IO.File]::Create((Join-Path $script:root ($name+'.png')));try{$encoder.Save($stream)}finally{$stream.Dispose()}
}
function Test-FoxCore {
 & $script:foxCoreV18
 foreach($color in @('Silver','Ivory','Orange','Crimson','Teal')){
  $before=& $script:foxV22Base 'Silver';$after=Get-FoxFrames $color
  Assert-Refinement ($after.idle[0] -eq $after.walk[0]) 'Idle does not use the walking entry pose.'
  foreach($key in @('walk','tail','sleep','wake','jump')){for($i=0;$i -lt $before[$key].Count;$i++){
   if(($key -eq 'sleep' -and $i -eq 0) -or ($key -in @('wake','jump') -and $i -eq $before[$key].Count-1) -or ($key -eq 'jump' -and $i -eq 0)){continue}
   $expected=[FoxCoatV22]::Map((Get-FoxCycleBytes $before[$key][$i]),$color)
   Assert-Refinement ([Convert]::ToBase64String($expected) -eq [Convert]::ToBase64String((Get-FoxCycleBytes $after[$key][$i]))) 'Coat mapping changed geometry or protected markings.'
  }}
  $menu=Get-MenuFoxImage $color 'Crystal'
  Assert-Refinement ($menu.Source -eq $after.idle[0]) 'Menu does not share corrected idle cutout.'
 }
 foreach($style in @('Crystal','Retro Pixel')){foreach($heading in @(-1,1)){foreach($action in @('walk','run','chase')){
  Set-FoxAppearance 1 'Silver' $style;Reset-FoxTestFloor;$f=$script:fox;Set-FoxAction $action 30;$f.Facing=$heading;$f.Moving=$true
  $cycle=if($action -eq 'walk'){$f.Poses.walk}else{$f.Poses.run}
  foreach($phase in 0..($cycle.Count-1)){
   $f.Moving=$true;$f.Stride=$phase;Update-FoxPose ($f.Born+100);$source=$script:foxImage.Source;$raw=$f.LastPose;$width=$script:foxImage.Width
   $f.Moving=$false;Update-FoxPose ($f.Born+200)
   Assert-Refinement ($f.LastPose -eq $raw -and $script:foxImage.Source -eq $source -and $script:foxImage.Width -eq $width -and $script:foxImage.RenderTransform.ScaleX -eq $heading) 'Pause changes pose/size/heading.'
   Set-FoxAction 'idle' 2;Update-FoxPose ($f.Born+500)
   Assert-Refinement ($script:foxImage.Source -eq $source) 'Idle swaps the last animation frame.'
   Set-FoxAction $action 30;$f.Facing=$heading
  }
 }}}
 Set-FoxAppearance 1 'Silver' 'Crystal';Reset-FoxTestFloor;$f=$script:fox
 $b=Get-FoxBounds;Set-FoxPosition ($b.Left+$b.Width/2) ($b.Bottom/2);$f.Facing=1
 $right=Get-FoxSleepLetterLayout $f 3100;$f.Facing=-1;$leftLayout=Get-FoxSleepLetterLayout $f 3100
 foreach($i in 0..2){
  $w=@(18,25,32)[$i]*.6
  $r=$right.X+$right.Letters[$i].X+$w/2;$l=$leftLayout.X+$leftLayout.Letters[$i].X+$w/2
  Assert-Refinement ([Math]::Abs($r+$l-(2*$f.X+$script:foxImage.Width)) -lt .01) 'Sleep lettering does not mirror around the head.'
  Assert-Refinement ($right.Letters[$i].Y -eq $leftLayout.Letters[$i].Y) 'Left sleep lettering height differs.'
 }
 Reset-FoxTestFloor
 foreach($coat in @('Silver','Ivory','Orange','Crimson','Teal')){Set-FoxAppearance 1 $coat 'Crystal';Reset-FoxTestFloor;Update-FoxPose $script:desktopContext.Clock.Elapsed.TotalMilliseconds;Save-FoxDetailPreview $script:foxWindow ('DesktopCompanions_v22-coat-'+$coat)}
 [Console]::WriteLine('PASS: five coats map canonical Silver pixels exactly; protected markings unchanged; supplied standing pose shared by menu/idle; ZZZ mirrored.')
}
function Start-FoxTests {
 $script:foxTestStep=0;$script:foxTestTimer=[Windows.Threading.DispatcherTimer]::new();$script:foxTestTimer.Interval=[timespan]::FromMilliseconds(1200)
 $script:foxTestTimer.Add_Tick({try{switch($script:foxTestStep){
  0{Test-FoxCore;Show-FoxAppearance;$d=$script:appearanceWindow;$d.UpdateLayout();Save-AnimalMenuPreview $d 'DesktopCompanions_v22-fox-menu';Set-MenuAnimal $d.Tag 'Hummingbird';Assert-Refinement ($d.Tag.Palettes.Items[0].Tag -eq 'Ruby-throated') 'Bird choices missing.';Set-MenuAnimal $d.Tag 'Fox';$d.Tag.Palettes.SelectedIndex=4;$d.Tag.Style.SelectedIndex=1;Invoke-AnimalMenuTestButton $d.Tag.Apply;Assert-Refinement ($script:companionSettings.Palette -eq 'Teal' -and $script:companionSettings.BirdStyle -eq 'Retro Pixel') 'Live settings failed.';Set-FoxAppearance 1 'Silver' 'Crystal';Reset-FoxTestFloor;Set-FoxAction 'run' 30;$b=Get-FoxBounds;$script:fox.TargetX=$b.Right-$script:foxImage.Width;$script:foxTestX=$script:fox.X;$script:foxTestStride=$script:fox.Stride}
  1{Save-AnimalMenuPreview $script:foxWindow 'DesktopCompanions_v22-live-run';Assert-Refinement ([Math]::Abs($script:fox.X-$script:foxTestX) -gt 10 -and $script:fox.Stride -gt $script:foxTestStride) 'Live run did not move/animate.';Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v22-last-moving-frame';$script:foxTestSource=$script:foxImage.Source;$script:foxTestPose=$script:fox.LastPose;$script:foxTestWidth=$script:foxImage.Width;$script:foxTestHeading=$script:fox.Facing;$script:fox.PauseUntil=$script:desktopContext.Clock.Elapsed.TotalMilliseconds+3000;$script:foxTestX=$script:fox.X}
  2{Assert-Refinement ([Math]::Abs($script:fox.X-$script:foxTestX) -lt .01) 'Menu pause moved fox.';Assert-Refinement ($script:fox.Grounded -and $script:fox.LastPose -eq $script:fox.Poses.idle[0] -and $script:foxImage.Width -eq $script:foxTestWidth -and $script:fox.Facing -eq $script:foxTestHeading) 'Paused fox is not in a grounded balanced stand.';Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v22-stopped-frame';[Console]::WriteLine('PASS: native paused fox is grounded in a balanced stand with unchanged size and heading.');Set-FoxRest}
  3{Assert-Refinement ($script:fox.Rest -and $script:fox.Action -eq 'sleep') 'Live Rest did not stay asleep.'}
  4{$b=Get-FoxBounds;Set-FoxPosition ($b.Left+$b.Width/2) ($script:fox.Ground-(Get-FoxFoot));$script:fox.Facing=-1;Update-FoxPose ($script:fox.Born+3000);Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v22-sleep-left';$script:fox.Facing=1;Update-FoxPose ($script:fox.Born+3000);Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v22-sleep-right';Update-FoxPose ($script:fox.Born+3000);Save-AnimalMenuPreview $script:foxWindow 'DesktopCompanions_v22-fox-runtime';[Console]::WriteLine('PASS: native appearance apply, live run/cadence, menu pause, persistent sleep, runtime render.');$script:foxTestTimer.Stop()
   if($SwitchTest -and [int]$saved.TestHop -lt 1){Show-FoxAppearance;$choices=$script:appearanceWindow.Tag;Invoke-AnimalMenuTestButton $choices.BirdCard.Parent;$choices.Name.Text='Switch Bird';$choices.Size.SelectedIndex=0;Invoke-AnimalMenuTestButton $choices.Apply;[Console]::WriteLine('PASS: fox-to-hummingbird Confirm requests safe replacement.')}else{$script:foxWindow.Close()}}
 };$script:foxTestStep++}catch{[Console]::Error.WriteLine($_.ToString()+"`n"+$_.ScriptStackTrace);$script:foxTestTimer.Stop();$script:foxWindow.Close();[Environment]::Exit(1)}});$script:foxTestTimer.Start()
}



