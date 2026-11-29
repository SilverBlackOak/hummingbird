$script:foxV30Initialize=${function:Initialize-FoxAutonomyGround}
$script:foxV30SetAction=${function:Set-FoxActionGround}
$script:foxV30Motion=${function:Update-FoxMotionGround}
$script:foxV30Pose=${function:Update-FoxPoseGround}
function Initialize-FoxAutonomyMotionV30 {
 & $script:foxV30Initialize
}



