param(
    [ValidateSet("both", "claude", "antigravity")]
    [string]$Target = "both"
)

$ErrorActionPreference = "Stop"
$srcRoot = Join-Path $PSScriptRoot "skills"
$skills = @(
    "roblox-stylized-pbr-art",
    "roblox-weapons-and-items",
    "roblox-combat-animation",
    "roblox-stylized-modeling"
)

function Copy-SkillsTo([string]$destRoot, [string]$label) {
    if (-not (Test-Path $destRoot)) {
        New-Item -ItemType Directory -Path $destRoot -Force | Out-Null
    }
    foreach ($s in $skills) {
        $src = Join-Path $srcRoot $s
        $dst = Join-Path $destRoot $s
        if (Test-Path $dst) {
            Remove-Item -Path $dst -Recurse -Force
        }
        Copy-Item -Path $src -Destination $dst -Recurse -Force
        Write-Host "  [OK] $label -> $dst" -ForegroundColor Green
    }
}

Write-Host "`nInstalling Roblox Studio Pro Skills ($Target)..." -ForegroundColor Cyan

if ($Target -eq "both" -or $Target -eq "claude") {
    Copy-SkillsTo (Join-Path $HOME ".claude\skills") "Claude Code"
}
if ($Target -eq "both" -or $Target -eq "antigravity") {
    Copy-SkillsTo (Join-Path $HOME ".gemini\config\skills") "Antigravity"
}

Write-Host "`nDone! Restart or open a new session in Claude Code / Antigravity to use all 4 skills.`n" -ForegroundColor Cyan
