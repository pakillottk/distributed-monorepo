param(
    [Parameter(Mandatory=$true)]
    [string]$csprojPath
)

# Carpeta del proyecto
$projectDir = Split-Path -Parent "../$csprojPath"
$projectName = Split-Path -Leaf $projectDir

# Ruta del shared folder
$sharedRoot = "../dev-shared"
$sharedPath = Join-Path $sharedRoot $projectName

# Crear carpeta raíz si no existe
if (-Not (Test-Path $sharedRoot)) {
    New-Item -ItemType Directory -Path $sharedRoot | Out-Null
}

# Crear junction si no existe
if (-Not (Test-Path $sharedPath)) {
    New-Item -ItemType Junction -Path $sharedPath -Target $projectDir | Out-Null
    Write-Host "Junction creada: $sharedPath → $projectDir"
} else {
    Write-Host "Junction ya existe: $sharedPath"
}

# Añadir a la solución si no está ya
$solutionPath = "./MainApp.sln"
$pattern = [regex]::Escape($projectName)

$alreadyInSolution = Select-String -Path $solutionPath -Pattern $pattern -Quiet

if (-Not $alreadyInSolution) {
    dotnet sln $solutionPath add "$sharedPath/$(Split-Path -Leaf $csprojPath)"
    Write-Host "$projectName añadido a la solución ✅"
} else {
    Write-Host "$projectName ya estaba en la solución"
}
