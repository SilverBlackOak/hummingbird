function Test-BirdRuntimeState {
 $runtime=$script:birdRuntime
 Assert-Refinement ($script:desktopContext.Random -is [Random]) 'Shared random service is unavailable.'
 Assert-Refinement ($script:desktopContext.Clock -is [Diagnostics.Stopwatch] -and $script:desktopContext.Clock.IsRunning) 'Shared clock is unavailable or stopped.'
 Assert-Refinement ($runtime.State -eq 'idle') 'Bird runtime did not start idle.'
 Assert-Refinement ($runtime.StateUntil -is [datetime] -and $runtime.StateUntil -eq [datetime]::MaxValue) 'Bird state deadline has the wrong type or initial value.'
 Assert-Refinement ($runtime.TargetX -ge 0 -and $runtime.TargetX -le $window.Width-$bird.Width -and $runtime.TargetY -ge 0 -and $runtime.TargetY -le $window.Height-$bird.Height) 'Bird runtime target is outside the desktop window.'
 Assert-Refinement ($runtime.HoverUntil -is [datetime] -and $runtime.HoverUntil -eq [datetime]::MinValue) 'Bird hover deadline has the wrong type or initial value.'
 Assert-Refinement ($runtime.Facing -eq 1 -and -not $runtime.Dragging) 'Bird runtime heading or drag state has the wrong initial value.'
 Assert-Refinement ($runtime.PressAt -is [datetime] -and $runtime.PressAt -eq [datetime]::MinValue) 'Bird press time has the wrong type or initial value.'
 Assert-Refinement ($runtime.DragOffset -is [System.Windows.Point] -and $runtime.DragOffset.X -eq 0 -and $runtime.DragOffset.Y -eq 0) 'Bird drag offset has the wrong type or initial value.'
 Assert-Refinement ($runtime.LastFrameTime -ge 0 -and $runtime.EatenCount -eq 0) 'Bird frame time or food counter has the wrong initial value.'
 [Console]::WriteLine('PASS: Bird state, movement, drag and frame fields share one runtime object with the baseline values.')
}
