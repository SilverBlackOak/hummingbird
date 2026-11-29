# Schedule autonomous hummingbird behavior after movement and interaction updates.
function Update-BirdBehaviorPolicy([datetime]$now,[bool]$locked,[double]$cursorX,[double]$cursorY) {
 if ($now -gt $script:nextPlay -and -not $script:itemDrag -and -not $locked -and -not $script:spiderActive -and $script:foodItems.Count -eq 0) { Start-NaturePlay 'Butterflies'; $script:nextPlay = $now.AddMinutes(2) }
 if ($now -gt $script:nextNatureVisit -and -not $locked -and -not $script:spiderActive -and -not $script:gift -and $script:foodItems.Count -eq 0 -and $script:playSprites.Count -eq 0) { Start-NaturePlay $(if ($script:random.Next(2) -eq 0) { 'Butterflies' } else { 'Leaves' }); $script:nextNatureVisit=$now.AddSeconds(75+$script:random.Next(60)) }
 if ($now -gt $script:nextCursorVisit -and -not $locked -and -not $script:spiderActive -and -not $script:gift -and $script:foodItems.Count -eq 0 -and $script:playSprites.Count -eq 0 -and -not $script:cursorVisit) { Start-CursorVisit ($cursorX-$left) ($cursorY-$top) }
 if ($now -gt $script:nextWaterfall -and -not $script:itemDrag -and -not $locked) { Start-Waterfall; $script:nextWaterfall = $now.AddMinutes(5) }
 if ($now -gt $script:nextSpider -and -not $script:itemDrag -and -not $locked) { Start-Spider; $script:nextSpider = $now.AddMinutes(8 + $script:random.NextDouble()*4) }
 if ($now -gt $script:nextNap -and -not $locked -and -not $script:spiderActive -and $script:foodItems.Count -eq 0 -and -not $script:gift -and $script:playSprites.Count -eq 0 -and -not $script:cursorVisit) { $seconds = if ($script:random.Next(4) -eq 0) { 5 } else { 15 }; Show-State 'sleeping' 'Z z'; $script:birdRuntime.StateUntil=$now.AddSeconds($seconds); $script:nextNap=$now.AddSeconds(75+$script:random.Next(75)) }
}
