$script:foxP0NativeTests=${function:Start-FoxTests}
function Start-FoxTests {
 try {
 Set-FoxAppearance 1 'Silver' 'Crystal';Reset-FoxTestFloor
 # Reproduce the stale walking display position while standing and dragging.
 $f=$script:fox;$f.LastPose=$f.Poses.run[0];$f.WalkRenderedPose=$f.LastPose;$f.WalkDisplayX=$f.X
 $f.Action='idle';$f.Dragging=$false
 $script:foxDragPointerTest=[Windows.Point]::new($f.X+40,$f.Y+60)
 $pressEvent=[Windows.Input.MouseButtonEventArgs]::new([Windows.Input.Mouse]::PrimaryDevice,[Environment]::TickCount,[Windows.Input.MouseButton]::Left)
 $pressEvent.RoutedEvent=[Windows.UIElement]::PreviewMouseLeftButtonDownEvent
 $script:foxImage.RaiseEvent($pressEvent)
 Assert-Refinement $script:foxImage.IsMouseCaptured 'Native test could not capture the mouse.'
 $script:foxP0DesiredX=$f.X+80;$script:foxP0DesiredY=$f.Y-180
 $script:foxDragPointerTest=[Windows.Point]::new($script:foxP0DesiredX+40,$script:foxP0DesiredY+60)
 Move-FoxDrag ([Windows.Point]::new($f.X+40,$f.Y+60))
 Assert-Refinement ($f.Dragging -and [Math]::Abs($f.X-$script:foxP0DesiredX) -lt .001 -and [Math]::Abs($f.Y-$script:foxP0DesiredY) -lt .001) 'A fast drag with stale WPF coordinates did not follow the live pointer.'
 Update-FoxPose $script:desktopContext.Clock.Elapsed.TotalMilliseconds
 Assert-Refinement ([Math]::Abs([Windows.Controls.Canvas]::GetLeft($script:foxImage)-$f.X) -lt .001 -and [Math]::Abs([Windows.Controls.Canvas]::GetTop($script:foxImage)-$f.Y) -lt .001) 'Dragging reused a stale walking draw position.'
 Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v43-drag-held'
 $releaseX=$f.X;$releaseY=$f.Y;End-FoxDrag | Out-Null
 $script:foxDragPointerTest=$null
 Assert-Refinement ($f.X -eq $releaseX -and $f.Y -eq $releaseY) 'Native release teleported the root.'
 Update-FoxMotion $script:desktopContext.Clock.Elapsed.TotalMilliseconds .016 0 0
 Update-FoxPose $script:desktopContext.Clock.Elapsed.TotalMilliseconds
 Assert-Refinement ([Math]::Abs([Windows.Controls.Canvas]::GetLeft($script:foxImage)-$releaseX) -lt .001 -and [Math]::Abs([Windows.Controls.Canvas]::GetTop($script:foxImage)-$releaseY) -lt 1) 'Native first drop frame teleported.'
 Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v43-drag-released'
 $start=$script:desktopContext.Clock.Elapsed.TotalMilliseconds
 for($i=1;$i -le 200;$i++){
  $beforeX=$f.X;$beforeY=$f.Y;$beforeVy=[Math]::Abs($f.VerticalVelocity)
  Update-FoxMotion ($start+$i*16) .016 0 0
  Update-FoxPose ($start+$i*16)
  Assert-Refinement ([Math]::Abs($f.X-$beforeX) -lt 4 -and [Math]::Abs($f.Y-$beforeY) -le [Math]::Max(4,($beforeVy+15)*.016+2)) 'Drop or post-landing activity changed position discontinuously.'
 }
 Assert-Refinement ($f.Grounded -and -not $f.Jump -and $f.MotionCorrections -eq 0) 'Native drop did not land cleanly.'
 Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v43-drag-landed'
 # A cached idle bitmap must never restore the pre-drag screen position.
 $f.Action='idle';$f.WalkRenderedPose=$f.LastPose;$f.WalkDisplayX=$f.X-400
 Update-FoxPose ($start+3300)
 Assert-Refinement ([Math]::Abs([Windows.Controls.Canvas]::GetLeft($script:foxImage)-$f.X) -lt .001) 'Idle render restored the old root.'
 # Holding a stationary mouse during flight must not grab the original press location.
 $f.PressAt=$start-600;$f.Offset=[Windows.Point]::new(40,60)
 $f.DragPressPointer=[Windows.Point]::new($f.X+40,$f.Y+60)
 $script:foxDragPointerTest=$f.DragPressPointer
 Start-FoxFlightV40 0 -100
 $script:foxImage.CaptureMouse() | Out-Null
 $f.Y-=10;$heldX=$f.X;$heldY=$f.Y
 Move-FoxDrag $null
 Assert-Refinement (-not $f.Dragging -and $f.X -eq $heldX -and $f.Y -eq $heldY) 'Stationary airborne hold teleported to the press root.'
 $script:foxDragPointerTest=[Windows.Point]::new($f.DragPressPointer.X+8,$f.DragPressPointer.Y)
 Move-FoxDrag $null
 Assert-Refinement ($f.Dragging -and [Math]::Abs($f.X-$heldX-8) -lt .001 -and $f.Y -eq $heldY) 'Airborne grab restored an old offset.'
 End-FoxDrag | Out-Null;$script:foxDragPointerTest=$null
 [Console]::WriteLine('PASS: real WPF capture, fast drag, drop through landing/resumption, idle rendering, stationary airborne hold, and airborne grab preserve root continuity.')
 $f.Jump=$null;$f.FlightPhase='grounded';$f.WalkRenderedPose=$null;$f.LastPose=$f.Poses.idle[0];Reset-FoxTestFloor
 $f=$script:fox;$b=Get-FoxBounds
 $script:foxP0TargetGround=$f.Ground-[Math]::Min(20.0,$f.Y-$b.Top-40)
 $surface=[FoxWindows+Surface]::new();$surface.Handle=424242
 $r=[FoxWindows+R]::new();$r.Left=[int](($b.Left+$left)*$script:dpiScale);$r.Right=[int](($b.Right+$left)*$script:dpiScale)
 $r.Bottom=[int](($script:foxP0TargetGround+$top)*$script:dpiScale);$r.Top=$r.Bottom-[int](180*$script:dpiScale);$surface.Rect=$r
 $script:foxWorldRuntime.SurfaceTest=@($surface);Update-FoxSupports $true
 Start-FoxJump ($f.X+25) $script:foxP0TargetGround
 $script:foxP0TestY=$f.Y;$script:foxP0TestBorn=$script:desktopContext.Clock.Elapsed.TotalMilliseconds
 $f.PauseUntil=$script:foxP0TestBorn+3000
 Set-FoxAction 'idle' 2
 $script:foxP0Timer=[Windows.Threading.DispatcherTimer]::new();$script:foxP0Timer.Interval=[timespan]::FromMilliseconds(100)
 $script:foxP0NativeStep=0
 $script:foxP0Timer.Add_Tick({try{
  $f=$script:fox;$step=$script:foxP0NativeStep
  if($step -eq 1){Assert-Refinement ($f.Jump -and $f.Y -lt $script:foxP0TestY) 'Native click pause froze flight.';Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v43-airborne'}
  if($step -ge 20){
   Assert-Refinement ($f.Grounded -and -not $f.Jump -and $f.Support.Kind -ne 'step') 'Native jump did not land on a real surface.'
   Assert-Refinement ($f.Action -eq 'idle' -and $f.LastPose -eq $f.Poses.idle[0]) 'Native landing did not finish in balanced stand.'
   Assert-Refinement ([Math]::Abs($f.Ground-$script:foxP0TargetGround) -le 1) 'Native fox failed to reach the higher window surface.'
   Assert-Refinement ($f.MotionCorrections -eq 0) 'Normal interaction required controller correction.'
   Save-FoxDetailPreview $script:foxWindow 'DesktopCompanions_v43-landed'
   $f.PauseUntil=0;$script:foxP0Timer.Stop();$script:foxWorldRuntime.SurfaceTest=$null;$f.FlightPhase='grounded';Reset-FoxTestFloor
   [Console]::WriteLine('PASS: native short local hop reaches a nearby window surface during click pause and queues idle until landing.')
   & $script:foxP0NativeTests
  }
  $script:foxP0NativeStep++
 }catch{[Console]::Error.WriteLine($_.ToString()+"`n"+$_.ScriptStackTrace);$script:foxP0Timer.Stop();$script:foxWindow.Close();[Environment]::Exit(1)}})
 $script:foxP0Timer.Start()
 }catch{[Console]::Error.WriteLine($_.ToString()+"`n"+$_.ScriptStackTrace);[Environment]::Exit(1)}
}
