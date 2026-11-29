param([switch]$SmokeTest,[switch]$InteractionTest,[switch]$ItemDragTest,[switch]$MenuTest,[switch]$FoxTest,[switch]$SwitchTest,[switch]$ResumeCompanion,[ValidateRange(0,2)][int]$TestSize=0)
$FoxTest=$FoxTest -or $SwitchTest
$SmokeTest=$SmokeTest -or $InteractionTest -or $ItemDragTest -or $MenuTest -or $FoxTest
$script:root = $PSScriptRoot
. (Join-Path $script:root 'desktop/Initialize-Desktop.ps1')
. (Join-Path $script:root 'bird/CompanionInteractions.ps1')
. (Join-Path $script:root 'bird/PetRefinements.ps1')
. (Join-Path $script:root 'bird/CompanionControls.ps1')
. (Join-Path $script:root 'bird/GardenActivities.ps1')
. (Join-Path $script:root 'bird/SpiderCounterattack.ps1')
. (Join-Path $script:root 'bird/NectarVisits.ps1')
. (Join-Path $script:root 'bird/GrowingGarden.ps1')
. (Join-Path $script:root 'ui/BirdStyles.ps1')
. (Join-Path $script:root 'bird/WaterfallFish.ps1')
. (Join-Path $script:root 'bird/BranchRoutines.ps1')
. (Join-Path $script:root 'bird/BumblebeeFlowers.ps1')
. (Join-Path $script:root 'bird/ItemDragging.ps1')
. (Join-Path $script:root 'bird/BirdBehaviorPolicy.ps1')
. (Join-Path $script:root 'ui/AnimalMenu.ps1')
. (Join-Path $script:root 'fox/FoxArt.ps1')
. (Join-Path $script:root 'fox/FoxArtV15.ps1')
. (Join-Path $script:root 'fox/FoxArtV16.ps1')
. (Join-Path $script:root 'fox/FoxArtV18.ps1')
. (Join-Path $script:root 'fox/FoxArtV21.ps1')
. (Join-Path $script:root 'fox/FoxArtV22.ps1')
. (Join-Path $script:root 'fox/FoxArtV28.ps1')
. (Join-Path $script:root 'fox/FoxArtV30.ps1')
. (Join-Path $script:root 'fox/FoxArtV31.ps1')
. (Join-Path $script:root 'fox/FoxArtV32.ps1')
. (Join-Path $script:root 'fox/FoxArtV33.ps1')
. (Join-Path $script:root 'fox/FoxArtV34.ps1')
. (Join-Path $script:root 'ui/FoxMenu.ps1')
. (Join-Path $script:root 'fox/FoxRuntime.ps1')
. (Join-Path $script:root 'fox/FoxWorld.ps1')
. (Join-Path $script:root 'fox/FoxAutonomy.ps1')
. (Join-Path $script:root 'fox/FoxMotionV30.ps1')
. (Join-Path $script:root 'fox/FoxMotionV34.ps1')
. (Join-Path $script:root 'fox/FoxMotionDispatchV34.ps1')
. (Join-Path $script:root 'fox/FoxPhysicsV40.ps1')
. (Join-Path $script:root 'fox/FoxNoWalkV45.ps1')
. (Join-Path $script:root 'fox/FoxCarryV46.ps1')
. (Join-Path $script:root 'fox/FoxRoarV47.ps1')
. (Join-Path $script:root 'fox/FoxBehaviorPolicy.ps1')
if ($FoxTest) {
    . (Join-Path $script:root 'tests/FoxTestsV22.ps1')
    . (Join-Path $script:root 'tests/FoxTestsV30.ps1')
    . (Join-Path $script:root 'tests/FoxTestsV31.ps1')
    . (Join-Path $script:root 'tests/FoxTestsV32.ps1')
    . (Join-Path $script:root 'tests/FoxTestsV33.ps1')
    . (Join-Path $script:root 'tests/FoxTestsV34.ps1')
    . (Join-Path $script:root 'tests/FoxPhysicsTestsV40.ps1')
    . (Join-Path $script:root 'tests/FoxTestsV45.ps1')
    . (Join-Path $script:root 'tests/FoxCarryTestsV46.ps1')
    . (Join-Path $script:root 'tests/FoxRoarTestsV47.ps1')
    . (Join-Path $script:root 'tests/FoxReturnTestsV48.ps1')
    . (Join-Path $script:root 'tests/FoxRuntimeStateTests.ps1')
    . (Join-Path $script:root 'tests/FoxBehaviorCommandTests.ps1')
}
if ($InteractionTest) {
    . (Join-Path $script:root 'tests/BirdBehaviorPolicyTests.ps1')
    . (Join-Path $script:root 'tests/BirdRuntimeStateTests.ps1')
}
. (Join-Path $script:root 'session/Select-Companion.ps1')
if ($script:selectionCancelled) { exit 0 }
if ($setup.Tag.Animal -eq 'Fox') {
    Invoke-FoxRuntime ([bool]$FoxTest)
} else {
    . (Join-Path $script:root 'bird/Start-Bird.ps1')
    Start-BirdRuntime
}
Save-CompanionSwitch

