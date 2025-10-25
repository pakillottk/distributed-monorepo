param(
    [Parameter(Mandatory=$true)]
    [string]$packageName,
    [Parameter(Mandatory=$true)]
    [string]$packageVersion
)

$mainAppProj = "./MainApp.csproj"
$sharedRoot = "../dev-shared"
$packagePropsFile = "./Directory.Packages.props"

# 1️⃣ Crear Directory.Packages.props si no existe
if (-Not (Test-Path $packagePropsFile)) {
    $content = @"
<Project>
  <ItemGroup>
  </ItemGroup>
</Project>
"@
    $content | Out-File -Encoding UTF8 $packagePropsFile
    Write-Host "Created $packagePropsFile"
}

# 2️⃣ Añadir PackageVersion
[xml]$propsXml = Get-Content $packagePropsFile
$itemGroup = $propsXml.Project.ItemGroup | Where-Object { $_.PackageVersion }
if (-not $itemGroup) {
    $itemGroup = $propsXml.CreateElement("ItemGroup", $propsXml.Project.NamespaceURI)
    $propsXml.Project.AppendChild($itemGroup) | Out-Null
}

$exists = $propsXml.SelectSingleNode("//PackageVersion[@Include='$packageName']")
if (-not $exists) {
    $pkgNode = $propsXml.CreateElement("PackageVersion", $propsXml.Project.NamespaceURI)
    $pkgNode.SetAttribute("Include", $packageName)
    $pkgNode.SetAttribute("Version", $packageVersion)
    $itemGroup.AppendChild($pkgNode) | Out-Null
    $propsXml.Save($packagePropsFile)
    Write-Host ("Added {0} version {1} to {2}" -f $packageName, $packageVersion, $packagePropsFile)
} else {
    Write-Host ("{0} already exists in {1}" -f $packageName, $packagePropsFile)
}

# 3️⃣ Modificar MainApp.csproj
[xml]$projXml = Get-Content $mainAppProj

$itemGroup = $projXml.Project.ItemGroup | Where-Object { $_.ProjectReference -or $_.PackageReference }
if (-not $itemGroup) {
    $itemGroup = $projXml.CreateElement("ItemGroup", $projXml.Project.NamespaceURI)
    $projXml.Project.AppendChild($itemGroup) | Out-Null
}

$existsProjRef = $projXml.SelectSingleNode("//ProjectReference[contains(@Include,'$packageName')]")
if (-not $existsProjRef) {
    $projRef = $projXml.CreateElement("ProjectReference", $projXml.Project.NamespaceURI)
    $projRef.SetAttribute("Include", "$sharedRoot\$packageName\$packageName.csproj")
    $projRef.SetAttribute('Condition', "'`$(Configuration)`'=='Debug' and Exists('../dev-shared/$packageName/$packageName.csproj')")

    $itemGroup.AppendChild($projRef) | Out-Null

    $pkgRef = $projXml.CreateElement("PackageReference", $projXml.Project.NamespaceURI)
    $pkgRef.SetAttribute("Include", $packageName)
    $pkgRef.SetAttribute('Condition', "'`$(Configuration)`'!='Debug' or !Exists('../dev-shared/$packageName/$packageName.csproj')")

    $itemGroup.AppendChild($pkgRef) | Out-Null

    $projXml.Save($mainAppProj)
    Write-Host ("Added conditional ProjectReference and PackageReference for {0}" -f $packageName)
} else {
    Write-Host ("Conditional reference for {0} already exists" -f $packageName)
}

Write-Host "✅ Done"
