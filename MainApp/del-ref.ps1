param([string]$projectName)

$sharedPath = "../dev-shared/$projectName"

# intentar quitar de la solución (si existe)
dotnet sln "./MainApp.sln" remove "$sharedPath/$projectName.csproj" 2>$null

# quitar symlink si existe
if (Test-Path $sharedPath) {
    Remove-Item $sharedPath -Recurse -Force
}

Write-Host "$projectName desactivado ✅"