# Distributed Monorepo - Proof of Concept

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
