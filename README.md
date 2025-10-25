# Distributed Monorepo - Proof of Concept

[🇪🇸 Spanish Version](#versión-en-español) | [🇬🇧 English Version](#english-version)

---

## English Version

## 📋 Overview

This project is a **proof of concept** that demonstrates how to manage dependencies in a .NET environment where:

- **In Production**: The application consumes libraries as published NuGet packages
- **In Development**: Developers need to work with library source code for more efficient development and debugging

This approach combines the best of both worlds: the simplicity of NuGet packages in production and the flexibility of project references in development.

## 🎯 Problem It Solves

In large projects with multiple distributed libraries, developers face several challenges:

1. **Difficult debugging**: With NuGet packages, it's hard to debug and understand dependency code
2. **Slow development cycle**: Modifying a library requires packaging, publishing, and updating in each consuming project
3. **Complex synchronization**: Keeping multiple repositories synchronized is error-prone
4. **Fragmented experience**: Different configurations between development and production can cause inconsistencies

## 🔧 Implemented Solution

### Conditional References Approach

The project uses **conditional references** in the `.csproj` file that automatically change based on:

- **Build Configuration** (Debug vs Release)
- **Local project existence** (via junctions/symlinks)

```xml
<ItemGroup>
  <!-- In Debug AND if local project exists → ProjectReference -->
  <ProjectReference Include="../dev-shared\Lib.One\Lib.One.csproj" 
                    Condition="'$(Configuration)'=='Debug' and Exists('../dev-shared/Lib.One/Lib.One.csproj')" />
  
  <!-- In Release OR if local project does NOT exist → PackageReference -->
  <PackageReference Include="Lib.One" 
                    Condition="'$(Configuration)'!='Debug' or !Exists('../dev-shared/Lib.One/Lib.One.csproj')" />
</ItemGroup>
```

### Project Structure

```
distributed-monorepo/
├── MainApp/                      # Main application (WPF .NET 5)
│   ├── MainApp.csproj           # With conditional references
│   ├── Directory.Packages.props # Centralized version management
│   ├── add-ref.ps1              # Script: Enable library development
│   ├── del-ref.ps1              # Script: Disable library development
│   └── add-dep.ps1              # Script: Add new dependency
│
├── dev-shared/                  # Folder for junctions to local projects
│   ├── Lib.One/ → (junction)   # Points to Lib.One project when active
│   └── Lib.Two/ → (junction)   # Points to Lib.Two project when active
│
├── Lib.One/                     # Shared library (netstandard2.0)
│   └── Lib.One.csproj
│
└── Lib.Two/                     # Shared library (netstandard2.0)
    └── Lib.Two.csproj
```

## 🚀 Usage

### Enable Development Mode for a Library

To work with the source code of an existing library:

```powershell
cd MainApp
.\add-ref.ps1 -csprojPath "Lib.One/Lib.One.csproj"
```

**What does this script do?**
1. Creates a **junction** (Windows symlink) in `dev-shared/Lib.One` pointing to the real project
2. Adds the project to `MainApp.sln` for easy navigation
3. MSBuild will now automatically use `ProjectReference` instead of `PackageReference`

> ⚠️ **Important**: After running `add-ref.ps1`, it's recommended to do a `dotnet clean` and rebuild to ensure debugging works correctly:
> ```powershell
> dotnet clean
> dotnet build -c Debug
> ```
> This removes the previous NuGet package binaries and forces compilation from source code.

### Disable Development Mode

To go back to using the NuGet package:

```powershell
.\del-ref.ps1 -projectName "Lib.One"
```

**What does this script do?**
1. Removes the junction from `dev-shared/Lib.One`
2. Removes the project from the solution
3. MSBuild automatically reverts to using `PackageReference`

### Add New Dependency

To configure a new dependency with support for both modes:

```powershell
.\add-dep.ps1 -packageName "Lib.Three" -packageVersion "2.1.0"
```

**What does this script do?**
1. Adds the version to `Directory.Packages.props`
2. Configures conditional references in `MainApp.csproj`
3. Leaves the project ready to use `add-ref.ps1` when needed

## 💡 Benefits of This Approach

### 1. **Total Flexibility**
- Switch between NuGet package and source code without modifying project files
- Each developer can enable only the libraries they need to modify

### 2. **Transparent Debugging**
- Direct step-through debugging into library code
- Full IntelliSense with all source code information
- Set breakpoints in libraries during development

### 3. **Agile Development**
- Changes in libraries are reflected immediately (no repackaging)
- Faster incremental compilation
- Immediate feedback when modifying dependencies

### 4. **Production Safety**
- Release builds always use versioned NuGet packages
- No risk of deploying unpublished code
- Centralized version control in `Directory.Packages.props`

### 5. **Improved Collaboration**
- Each developer configures only what they need
- No version control conflicts due to different configurations
- Junctions are not committed (they're in `.gitignore`)

### 6. **Version Management**
- `Directory.Packages.props` centralizes NuGet versions
- Easy to update multiple dependencies at once
- Compatible with NuGet's [Central Package Management](https://learn.microsoft.com/nuget/consume-packages/central-package-management)

### 7. **Deterministic Build**
- Release configuration always uses exact NuGet versions
- CI/CD works without special configuration
- Guaranteed reproducibility across different environments

## 🔍 How It Works

### MSBuild Conditions

The system is based on two MSBuild conditions:

1. **`'$(Configuration)'=='Debug'`**: Checks if we're in Debug mode
2. **`Exists('../dev-shared/Lib.One/Lib.One.csproj')`**: Checks if the local project exists

The combination creates three scenarios:

| Scenario | Configuration | Project Exists | Reference Used |
|----------|--------------|----------------|----------------|
| Active development | Debug | ✅ Yes | `ProjectReference` |
| Normal development | Debug | ❌ No | `PackageReference` |
| Production | Release | ❓ Either | `PackageReference` |

### Windows Junctions

**Junctions** (also called soft links or directory junctions) are like shortcuts at the file system level:

- Don't duplicate files (save space)
- MSBuild treats them as regular folders
- Created with `New-Item -ItemType Junction`
- Not included in Git (add `dev-shared/` to `.gitignore`)

## 📦 Key File Structure

### MainApp.csproj
Contains the conditional references that allow automatic switching between modes.

### Directory.Packages.props
Uses [Central Package Management](https://learn.microsoft.com/nuget/consume-packages/central-package-management) to:
- Centralize NuGet versions
- Avoid version conflicts
- Facilitate bulk updates

### PowerShell Scripts
- **add-ref.ps1**: Automates enabling development mode
- **del-ref.ps1**: Automates disabling development mode
- **add-dep.ps1**: Configures new dependencies with the correct pattern

## 🧪 Test Locally - Initial Setup

To test this proof of concept on your machine, you need to create a local NuGet repository and generate the packages.

### 1. Create Local NuGet Repository

First, create a folder that will act as your local NuGet feed:

```powershell
# Create folder for local repository
mkdir C:\LocalNuGet
```

### 2. Configure NuGet to Use the Local Repository

Add the local repository to your NuGet sources:

```powershell
# Add local NuGet source
dotnet nuget add source C:\LocalNuGet --name "LocalDev"

# Verify it was added correctly
dotnet nuget list source
```

You should see something like:
```
Registered Sources:
  1.  nuget.org [Enabled]
      https://api.nuget.org/v3/index.json
  2.  LocalDev [Enabled]
      C:\LocalNuGet
```

### 3. Package and Publish the Libraries

For each library (Lib.One and Lib.Two), generate the NuGet package:

```powershell
# Package Lib.One
cd Lib.One
dotnet pack -c Release -o C:\LocalNuGet
cd ..

# Package Lib.Two
cd Lib.Two
dotnet pack -c Release -o C:\LocalNuGet
cd ..
```

This will create `.nupkg` files in `C:\LocalNuGet`:
- `Lib.One.1.0.0.nupkg`
- `Lib.Two.1.0.0.nupkg`

### 4. Configure Versions in MainApp

Make sure `Directory.Packages.props` has the correct versions:

```xml
<Project>
  <ItemGroup>
    <PackageVersion Include="Lib.One" Version="1.0.0" />
    <PackageVersion Include="Lib.Two" Version="1.0.0" />
  </ItemGroup>
</Project>
```

### 5. Restore Packages in MainApp

```powershell
cd MainApp
dotnet restore
dotnet build -c Release
```

The **Release** build will use the NuGet packages from `C:\LocalNuGet`.

### 6. Test Development Mode

Now enable development mode for a library:

```powershell
# Enable Lib.One development
.\add-ref.ps1 -csprojPath "Lib.One/Lib.One.csproj"

# Build in Debug (will use ProjectReference)
dotnet build -c Debug
```

### 7. Verify It Works

**In Release mode (NuGet):**
```powershell
dotnet build -c Release
# ✅ Uses packages from C:\LocalNuGet
```

**In Debug mode without junction:**
```powershell
.\del-ref.ps1 -projectName "Lib.One"
dotnet build -c Debug
# ✅ Uses packages from C:\LocalNuGet
```

**In Debug mode with junction:**
```powershell
.\add-ref.ps1 -csprojPath "Lib.One/Lib.One.csproj"
dotnet build -c Debug
# ✅ Uses project source code
```

### 🔄 Update Packages After Changes

If you modify a library and want to update the NuGet package:

```powershell
cd Lib.One

# Increment version in Lib.One.csproj (optional)
# <Version>1.0.1</Version>

# Repackage
dotnet pack -c Release -o C:\LocalNuGet

# Update version in MainApp/Directory.Packages.props
# <PackageVersion Include="Lib.One" Version="1.0.1" />

cd ../MainApp
dotnet restore --force-evaluate
dotnet build -c Release
```

### 🧹 Clean Local Repository

If you need to start from scratch:

```powershell
# Clear NuGet cache
dotnet nuget locals all --clear

# Remove packages from local repository
Remove-Item C:\LocalNuGet\*.nupkg

# Regenerate packages
cd Lib.One
dotnet pack -c Release -o C:\LocalNuGet
cd ../Lib.Two
dotnet pack -c Release -o C:\LocalNuGet
```

### 📝 Alternative Configuration with nuget.config

Instead of adding the source globally, you can create a `nuget.config` at the workspace root:

```xml
<?xml version="1.0" encoding="utf-8"?>
<configuration>
  <packageSources>
    <clear />
    <add key="nuget.org" value="https://api.nuget.org/v3/index.json" />
    <add key="LocalDev" value="C:\LocalNuGet" />
  </packageSources>
</configuration>
```

This makes the configuration portable and project-specific.

## 🛠️ Requirements

- .NET 5.0 or higher (for the main application)
- .NET Standard 2.0 (for the libraries)
- PowerShell 5.1 or higher
- Windows (due to junctions usage; use symlinks on Linux/Mac)
- Visual Studio 2019+ or VS Code with C# extensions

## 🎓 Use Cases

This pattern is ideal for:

1. **Teams with multiple microservices** sharing common libraries
2. **Enterprise projects** with internal libraries published to a private feed
3. **Framework development** where some developers work on the core
4. **Modular applications** with plugins or extensions as NuGet packages
5. **Gradual migration** from monorepo to multiple repositories

## ⚠️ Considerations

### Advantages
✅ No code duplication  
✅ Per-developer configuration (don't commit junctions)  
✅ Compatible with existing CI/CD  
✅ No additional tools required  
✅ Works with any IDE

### Limitations
⚠️ Junctions are Windows-specific (use symlinks on Linux/Mac)  
⚠️ Developers must have access to library repositories  
⚠️ Requires discipline to not commit changes without publishing NuGet

## 🔄 Alternatives Considered

| Approach | Pros | Cons |
|----------|------|------|
| **Pure monorepo** | Everything in one place | Grows indefinitely, slow builds |
| **Git submodules** | Integrated with Git | Complex, error-prone |
| **Visual Studio Workspace** | Native to VS | Doesn't work well with CI/CD |
| **Conditional references** ✅ | Perfect balance | Requires setup scripts |

## 📚 References

- [MSBuild Conditions](https://learn.microsoft.com/visualstudio/msbuild/msbuild-conditions)
- [Central Package Management](https://learn.microsoft.com/nuget/consume-packages/central-package-management)
- [Directory Junctions](https://learn.microsoft.com/windows/win32/fileio/hard-links-and-junctions)
- [Project References vs Package References](https://learn.microsoft.com/dotnet/core/project-sdk/msbuild-props#packagereference)

## 🤝 Contributing

This is a proof of concept. Feel free to adapt it to your specific needs.

### Possible Future Improvements
- [ ] Script to synchronize all junctions automatically
- [ ] Integration with `dotnet` CLI tool as an extension
- [ ] Multi-platform support (detect OS and use symlinks on Linux/Mac)
- [ ] Automatic version validation between local code and NuGet
- [ ] Git hook to prevent commits with active junctions

## 📄 License

This project is an educational example. Use it freely in your projects.

---

**Author**: Proof of Concept - Distributed Monorepo Pattern  
**Date**: 2025  
**Technologies**: .NET, MSBuild, PowerShell, NuGet

---
---
---

# Versión en Español

## 📋 Descripción

Este proyecto es un **proof of concept** que demuestra cómo gestionar dependencias en un entorno .NET donde:

- **En Producción**: La aplicación consume librerías como paquetes NuGet publicados
- **En Desarrollo**: Los desarrolladores necesitan trabajar con el código fuente de las librerías para desarrollo y depuración más eficiente

Este enfoque combina lo mejor de dos mundos: la simplicidad de paquetes NuGet en producción y la flexibilidad de referencias a proyectos en desarrollo.

## 🎯 Problema que Resuelve

En proyectos grandes con múltiples librerías distribuidas, los desarrolladores enfrentan varios desafíos:

1. **Depuración difícil**: Con paquetes NuGet, es complicado depurar y entender el código de las dependencias
2. **Ciclo de desarrollo lento**: Modificar una librería requiere empaquetar, publicar y actualizar en cada proyecto consumidor
3. **Sincronización compleja**: Mantener múltiples repositorios sincronizados es propenso a errores
4. **Experiencia fragmentada**: Diferentes configuraciones entre desarrollo y producción pueden causar inconsistencias

## 🔧 Solución Implementada

### Enfoque de Referencias Condicionales

El proyecto utiliza **referencias condicionales** en el archivo `.csproj` que cambian automáticamente según:

- **Configuración de Build** (Debug vs Release)
- **Existencia del proyecto local** (mediante junctions/symlinks)

```xml
<ItemGroup>
  <!-- En Debug Y si existe el proyecto local → ProjectReference -->
  <ProjectReference Include="../dev-shared\Lib.One\Lib.One.csproj" 
                    Condition="'$(Configuration)'=='Debug' and Exists('../dev-shared/Lib.One/Lib.One.csproj')" />
  
  <!-- En Release O si NO existe el proyecto local → PackageReference -->
  <PackageReference Include="Lib.One" 
                    Condition="'$(Configuration)'!='Debug' or !Exists('../dev-shared/Lib.One/Lib.One.csproj')" />
</ItemGroup>
```

### Estructura del Proyecto

```
distributed-monorepo/
├── MainApp/                      # Aplicación principal (WPF .NET 5)
│   ├── MainApp.csproj           # Con referencias condicionales
│   ├── Directory.Packages.props # Gestión centralizada de versiones
│   ├── add-ref.ps1              # Script: Activar desarrollo de una librería
│   ├── del-ref.ps1              # Script: Desactivar desarrollo de una librería
│   └── add-dep.ps1              # Script: Añadir nueva dependencia
│
├── dev-shared/                  # Carpeta para junctions a proyectos locales
│   ├── Lib.One/ → (junction)   # Apunta al proyecto Lib.One cuando está activo
│   └── Lib.Two/ → (junction)   # Apunta al proyecto Lib.Two cuando está activo
│
├── Lib.One/                     # Librería compartida (netstandard2.0)
│   └── Lib.One.csproj
│
└── Lib.Two/                     # Librería compartida (netstandard2.0)
    └── Lib.Two.csproj
```

## 🚀 Uso

### Activar Modo Desarrollo para una Librería

Para trabajar con el código fuente de una librería existente:

```powershell
cd MainApp
.\add-ref.ps1 -csprojPath "Lib.One/Lib.One.csproj"
```

**¿Qué hace este script?**
1. Crea una **junction** (symlink de Windows) en `dev-shared/Lib.One` apuntando al proyecto real
2. Añade el proyecto a la solución `MainApp.sln` para fácil navegación
3. MSBuild ahora usará automáticamente `ProjectReference` en lugar de `PackageReference`

> ⚠️ **Importante**: Después de ejecutar `add-ref.ps1`, es recomendable hacer un `dotnet clean` y recompilar para asegurar que la depuración funcione correctamente:
> ```powershell
> dotnet clean
> dotnet build -c Debug
> ```
> Esto elimina los binarios del paquete NuGet anterior y fuerza la compilación desde el código fuente.

### Desactivar Modo Desarrollo

Para volver a usar el paquete NuGet:

```powershell
.\del-ref.ps1 -projectName "Lib.One"
```

**¿Qué hace este script?**
1. Elimina la junction de `dev-shared/Lib.One`
2. Remueve el proyecto de la solución
3. MSBuild automáticamente vuelve a usar `PackageReference`

### Añadir Nueva Dependencia

Para configurar una nueva dependencia con soporte para ambos modos:

```powershell
.\add-dep.ps1 -packageName "Lib.Three" -packageVersion "2.1.0"
```

**¿Qué hace este script?**
1. Añade la versión a `Directory.Packages.props`
2. Configura las referencias condicionales en `MainApp.csproj`
3. Deja el proyecto listo para usar `add-ref.ps1` cuando sea necesario

## 💡 Beneficios del Enfoque

### 1. **Flexibilidad Total**
- Cambia entre paquete NuGet y código fuente sin modificar archivos del proyecto
- Cada desarrollador puede activar solo las librerías que necesita modificar

### 2. **Depuración Transparente**
- Step-through debugging directo en el código de las librerías
- IntelliSense completo con toda la información del código fuente
- Establecer breakpoints en librerías durante el desarrollo

### 3. **Desarrollo Ágil**
- Los cambios en librerías se reflejan inmediatamente (sin reempaquetar)
- Compilación incremental más rápida
- Feedback inmediato al modificar dependencias

### 4. **Seguridad en Producción**
- Las builds de Release siempre usan paquetes NuGet versionados
- No hay riesgo de desplegar código no publicado
- Control de versiones centralizado en `Directory.Packages.props`

### 5. **Colaboración Mejorada**
- Cada desarrollador configura solo lo que necesita
- No hay conflictos en control de versiones por diferentes configuraciones
- Las junctions no se commitean (están en `.gitignore`)

### 6. **Gestión de Versiones**
- `Directory.Packages.props` centraliza las versiones de NuGet
- Facilita actualizar múltiples dependencias a la vez
- Compatible con [Central Package Management](https://learn.microsoft.com/nuget/consume-packages/central-package-management) de NuGet

### 7. **Build Determinístico**
- La configuración de Release siempre usa versiones exactas de NuGet
- CI/CD funciona sin configuración especial
- Reproducibilidad garantizada en diferentes entornos

## 🔍 Cómo Funciona

### Condiciones de MSBuild

El sistema se basa en dos condiciones de MSBuild:

1. **`'$(Configuration)'=='Debug'`**: Verifica si estamos en modo Debug
2. **`Exists('../dev-shared/Lib.One/Lib.One.csproj')`**: Verifica si existe el proyecto local

La combinación crea tres escenarios:

| Escenario | Configuración | Proyecto Existe | Referencia Usada |
|-----------|--------------|-----------------|------------------|
| Desarrollo activo | Debug | ✅ Sí | `ProjectReference` |
| Desarrollo normal | Debug | ❌ No | `PackageReference` |
| Producción | Release | ❓ Cualquiera | `PackageReference` |

### Junctions de Windows

Las **junctions** (también llamadas soft links o directory junctions) son como accesos directos a nivel de sistema de archivos:

- No duplican archivos (ahorran espacio)
- MSBuild las trata como carpetas normales
- Se crean con `New-Item -ItemType Junction`
- No se incluyen en Git (añadir `dev-shared/` al `.gitignore`)

## 📦 Estructura de Archivos Clave

### MainApp.csproj
Contiene las referencias condicionales que permiten cambiar entre modos automáticamente.

### Directory.Packages.props
Usa [Central Package Management](https://learn.microsoft.com/nuget/consume-packages/central-package-management) para:
- Centralizar versiones de NuGet
- Evitar conflictos de versiones
- Facilitar actualizaciones masivas

### Scripts PowerShell
- **add-ref.ps1**: Automatiza la activación del modo desarrollo
- **del-ref.ps1**: Automatiza la desactivación del modo desarrollo
- **add-dep.ps1**: Configura nuevas dependencias con el patrón correcto

## 🧪 Probar Localmente - Setup Inicial

Para probar este proof of concept en tu máquina, necesitas crear un repositorio local de NuGet y generar los paquetes.

### 1. Crear Repositorio Local de NuGet

Primero, crea una carpeta que actuará como tu feed local de NuGet:

```powershell
# Crear carpeta para el repositorio local
mkdir C:\LocalNuGet
```

### 2. Configurar NuGet para Usar el Repositorio Local

Añade el repositorio local a tus fuentes de NuGet:

```powershell
# Añadir fuente local de NuGet
dotnet nuget add source C:\LocalNuGet --name "LocalDev"

# Verificar que se añadió correctamente
dotnet nuget list source
```

Deberías ver algo como:
```
Registered Sources:
  1.  nuget.org [Enabled]
      https://api.nuget.org/v3/index.json
  2.  LocalDev [Enabled]
      C:\LocalNuGet
```

### 3. Empaquetar y Publicar las Librerías

Para cada librería (Lib.One y Lib.Two), genera el paquete NuGet:

```powershell
# Empaquetar Lib.One
cd Lib.One
dotnet pack -c Release -o C:\LocalNuGet
cd ..

# Empaquetar Lib.Two
cd Lib.Two
dotnet pack -c Release -o C:\LocalNuGet
cd ..
```

Esto creará archivos `.nupkg` en `C:\LocalNuGet`:
- `Lib.One.1.0.0.nupkg`
- `Lib.Two.1.0.0.nupkg`

### 4. Configurar Versiones en MainApp

Asegúrate de que `Directory.Packages.props` tenga las versiones correctas:

```xml
<Project>
  <ItemGroup>
    <PackageVersion Include="Lib.One" Version="1.0.0" />
    <PackageVersion Include="Lib.Two" Version="1.0.0" />
  </ItemGroup>
</Project>
```

### 5. Restaurar Paquetes en MainApp

```powershell
cd MainApp
dotnet restore
dotnet build -c Release
```

La build de **Release** usará los paquetes NuGet de `C:\LocalNuGet`.

### 6. Probar el Modo Desarrollo

Ahora activa el modo desarrollo para una librería:

```powershell
# Activar desarrollo de Lib.One
.\add-ref.ps1 -csprojPath "Lib.One/Lib.One.csproj"

# Build en Debug (usará ProjectReference)
dotnet build -c Debug
```

### 7. Verificar que Funciona

**En modo Release (NuGet):**
```powershell
dotnet build -c Release
# ✅ Usa paquetes de C:\LocalNuGet
```

**En modo Debug sin junction:**
```powershell
.\del-ref.ps1 -projectName "Lib.One"
dotnet build -c Debug
# ✅ Usa paquetes de C:\LocalNuGet
```

**En modo Debug con junction:**
```powershell
.\add-ref.ps1 -csprojPath "Lib.One/Lib.One.csproj"
dotnet build -c Debug
# ✅ Usa código fuente del proyecto
```

### 🔄 Actualizar Paquetes Después de Cambios

Si modificas una librería y quieres actualizar el paquete NuGet:

```powershell
cd Lib.One

# Incrementar versión en Lib.One.csproj (opcional)
# <Version>1.0.1</Version>

# Reempaquetar
dotnet pack -c Release -o C:\LocalNuGet

# Actualizar versión en MainApp/Directory.Packages.props
# <PackageVersion Include="Lib.One" Version="1.0.1" />

cd ../MainApp
dotnet restore --force-evaluate
dotnet build -c Release
```

### 🧹 Limpiar Repositorio Local

Si necesitas empezar desde cero:

```powershell
# Limpiar caché de NuGet
dotnet nuget locals all --clear

# Eliminar paquetes del repositorio local
Remove-Item C:\LocalNuGet\*.nupkg

# Regenerar paquetes
cd Lib.One
dotnet pack -c Release -o C:\LocalNuGet
cd ../Lib.Two
dotnet pack -c Release -o C:\LocalNuGet
```

### 📝 Configuración Alternativa con nuget.config

En lugar de añadir la fuente globalmente, puedes crear un `nuget.config` en la raíz del workspace:

```xml
<?xml version="1.0" encoding="utf-8"?>
<configuration>
  <packageSources>
    <clear />
    <add key="nuget.org" value="https://api.nuget.org/v3/index.json" />
    <add key="LocalDev" value="C:\LocalNuGet" />
  </packageSources>
</configuration>
```

Esto hace la configuración portátil y específica del proyecto.

## 🛠️ Requisitos

- .NET 5.0 o superior (para la aplicación principal)
- .NET Standard 2.0 (para las librerías)
- PowerShell 5.1 o superior
- Windows (por el uso de junctions; en Linux/Mac usar symlinks)
- Visual Studio 2019+ o VS Code con extensiones de C#

## 🎓 Casos de Uso

Este patrón es ideal para:

1. **Equipos con múltiples microservicios** que comparten librerías comunes
2. **Proyectos empresariales** con librerías internas publicadas en feed privado
3. **Desarrollo de frameworks** donde algunos desarrolladores trabajan en el core
4. **Aplicaciones modulares** con plugins o extensiones como paquetes NuGet
5. **Migración gradual** de monorepo a múltiples repositorios

## ⚠️ Consideraciones

### Ventajas
✅ Sin duplicación de código  
✅ Configuración por desarrollador (no commitear junctions)  
✅ Compatible con CI/CD existente  
✅ No requiere herramientas adicionales  
✅ Funciona con cualquier IDE

### Limitaciones
⚠️ Junctions son específicas de Windows (usar symlinks en Linux/Mac)  
⚠️ Los desarrolladores deben tener acceso a los repositorios de las librerías  
⚠️ Requiere disciplina para no commitear cambios sin publicar NuGet

## 🔄 Alternativas Consideradas

| Enfoque | Pros | Contras |
|---------|------|---------|
| **Monorepo puro** | Todo en un lugar | Crece indefinidamente, builds lentos |
| **Git submodules** | Integrado en Git | Complejo, propenso a errores |
| **Workspace de Visual Studio** | Nativo de VS | No funciona bien con CI/CD |
| **Referencias condicionales** ✅ | Balance perfecto | Requiere scripts de setup |

## 📚 Referencias

- [MSBuild Conditions](https://learn.microsoft.com/visualstudio/msbuild/msbuild-conditions)
- [Central Package Management](https://learn.microsoft.com/nuget/consume-packages/central-package-management)
- [Directory Junctions](https://learn.microsoft.com/windows/win32/fileio/hard-links-and-junctions)
- [Project References vs Package References](https://learn.microsoft.com/dotnet/core/project-sdk/msbuild-props#packagereference)

## 🤝 Contribución

Este es un proof of concept. Siéntete libre de adaptarlo a tus necesidades específicas.

### Mejoras Futuras Posibles
- [ ] Script para sincronizar todas las junctions automáticamente
- [ ] Integración con `dotnet` CLI tool como extensión
- [ ] Soporte multiplataforma (detectar OS y usar symlinks en Linux/Mac)
- [ ] Validación automática de versiones entre código local y NuGet
- [ ] Hook de Git para prevenir commits con junctions activas

## 📄 Licencia

Este proyecto es un ejemplo educativo. Úsalo libremente en tus proyectos.

---

**Autor**: Proof of Concept - Distributed Monorepo Pattern  
**Fecha**: 2025  
**Tecnologías**: .NET, MSBuild, PowerShell, NuGet
