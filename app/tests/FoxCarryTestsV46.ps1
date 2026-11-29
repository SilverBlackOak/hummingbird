function Save-FoxCarryDetailPreview {
 $dialog=$script:foxWindow;$dialog.UpdateLayout();$bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new([int]$dialog.ActualWidth,[int]$dialog.ActualHeight,96,96,[Windows.Media.PixelFormats]::Pbgra32);$bitmap.Render($dialog)
 $x=[int][Math]::Max(0,$script:fox.X-20);$y=[int][Math]::Max(0,$script:fox.Y-20);$w=[int][Math]::Min($bitmap.PixelWidth-$x,$script:foxImage.Width+40);$h=[int][Math]::Min($bitmap.PixelHeight-$y,$script:foxImage.Width+40)
 $crop=[Windows.Media.Imaging.CroppedBitmap]::new($bitmap,[Windows.Int32Rect]::new($x,$y,$w,$h));$enc=[Windows.Media.Imaging.PngBitmapEncoder]::new();$enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($crop));$s=[IO.File]::Create((Join-Path $script:root 'DesktopCompanions_v46-held.png'));try{$enc.Save($s)}finally{$s.Dispose()}
}
function Test-FoxCarryRuntimeDefaults {
 $carryRuntime=$script:foxCarryRuntime;$expectedCarryProperties=@('Born','Frames','Image','Retro')
 $actualCarryProperties=@($carryRuntime.PSObject.Properties.Name | Sort-Object) -join ',';$expectedCarryProperties=@($expectedCarryProperties | Sort-Object) -join ','
 Assert-Refinement ($actualCarryProperties -eq $expectedCarryProperties -and $carryRuntime.Frames -is [hashtable] -and $carryRuntime.Frames.Count -eq 0 -and $carryRuntime.Retro -is [hashtable] -and $carryRuntime.Retro.Count -eq 0 -and $null -eq $carryRuntime.Image -and $null -eq $carryRuntime.Born) 'Fox carry runtime subsystem defaults changed.'
}
$script:foxV46Core=${function:Test-FoxCore}
function Test-FoxCore {
 & $script:foxV46Core
 foreach($coat in @('Silver','Ivory','Orange','Crimson','Teal')){
  $frames=Get-FoxCarryFrames $coat;$master=Get-FoxCycleBytes (Get-FoxFrames $coat).idle[0]
  Assert-Refinement ($frames.Count -eq 8) 'Held loop has missing frames.'
  foreach($frame in $frames){
   $p=Get-FoxCarryBytes $frame
   Assert-Refinement ([FoxWalkV34]::Opaque($p) -and [FoxWalkV34]::InPalette($p,$master)) 'Held pose has alpha or palette contamination.'
   Assert-Refinement ([FoxCarryPixelsV46]::Components($p,256,256) -eq 1) 'Held pose has detached pixels or body parts.'
   Assert-Refinement ([FoxCarryPixelsV46]::Components(([FoxCarryPixelsV46]::Retro($p)),64,64) -eq 1) 'Retro held pose has detached parts.'
  }
 }
 Reset-FoxTestFloor;$f=$script:fox;$width=$script:foxImage.Width;$height=$script:foxImage.Height
 $script:foxDragPointerTest=[Windows.Point]::new($f.X+40,$f.Y+60)
 $e=[Windows.Input.MouseButtonEventArgs]::new([Windows.Input.Mouse]::PrimaryDevice,[Environment]::TickCount,[Windows.Input.MouseButton]::Left);$e.RoutedEvent=[Windows.UIElement]::PreviewMouseLeftButtonDownEvent;$script:foxImage.RaiseEvent($e)
 Update-FoxPose $script:desktopContext.Clock.Elapsed.TotalMilliseconds
 Assert-Refinement ($script:foxImage.Opacity -eq 1 -and $script:foxCarryRuntime.Image.Visibility -ne 'Visible') 'A normal click activated the held pose.'
 $script:foxDragPointerTest=[Windows.Point]::new($f.X+70,$f.Y-120);Move-FoxDrag $null
 Assert-Refinement ($f.Dragging -and $script:foxImage.Opacity -eq 0 -and $script:foxCarryRuntime.Image.Visibility -eq 'Visible') 'A drag did not activate scruff holding.'
 $x=$f.X;$y=$f.Y;$now=$script:desktopContext.Clock.Elapsed.TotalMilliseconds;$first=$script:foxCarryRuntime.Image.Source
 Update-FoxPose ($now+230)
 Assert-Refinement ($script:foxCarryRuntime.Image.Source -ne $first -and $f.X -eq $x -and $f.Y -eq $y -and $script:foxImage.Width -eq $width -and $script:foxImage.Height -eq $height) 'Held animation changed physics or failed to advance.'
 $f.Facing=-1;Update-FoxPose ($now+340)
 Assert-Refinement ($script:foxCarryRuntime.Image.RenderTransform.ScaleX -eq -1) 'Held pose does not mirror.'
 Save-FoxCarryDetailPreview
 End-FoxDrag | Out-Null;$script:foxDragPointerTest=$null
 Assert-Refinement ($script:foxImage.Opacity -eq 1 -and $script:foxCarryRuntime.Image.Visibility -eq 'Collapsed' -and $f.X -eq $x -and $f.Y -eq $y -and $f.Jump) 'Release retained the held pose or teleported.'
 $f.Jump=$null;$f.FlightPhase='grounded';$f.PendingAction=$null;Reset-FoxTestFloor
 [Console]::WriteLine('PASS: eight held frames in five exact palettes, binary alpha, connected Crystal/Retro bodies, click-versus-drag gating, live frame advance, fixed collision size/root, mirrored held pose, and immediate continuous release.')
}
