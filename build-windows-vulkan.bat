@echo off
setlocal

set "REPO_DIR=%~dp0"
if "%REPO_DIR:~-1%"=="\" set "REPO_DIR=%REPO_DIR:~0,-1%"
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"

if not exist "%VSWHERE%" (
    echo Could not find vswhere.exe. Install Visual Studio with the C++ desktop workload.
    exit /b 1
)

for /f "tokens=* delims=" %%i in ('"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath') do set "VS_ROOT=%%i"
for /f "tokens=1 delims=." %%i in ('"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationVersion') do set "VS_MAJOR=%%i"

if not defined VS_ROOT (
    echo Could not find a Visual Studio 2019 or newer installation with the x64 C++ toolchain.
    exit /b 1
)

if "%VS_MAJOR%"=="16" set "GENERATOR=Visual Studio 16 2019"
if "%VS_MAJOR%"=="17" set "GENERATOR=Visual Studio 17 2022"
if "%VS_MAJOR%"=="18" set "GENERATOR=Visual Studio 18 2026"
if not defined GENERATOR (
    echo Unsupported Visual Studio version: %VS_MAJOR%.
    echo This script supports Visual Studio 2019, 2022, and 2026.
    exit /b 1
)

set "CMAKE=%VS_ROOT%\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"
if not exist "%CMAKE%" set "CMAKE="
if not defined CMAKE for /f "delims=" %%i in ('where cmake 2^>nul') do if not defined CMAKE set "CMAKE=%%i"
if not defined CMAKE (
    echo Could not find CMake. Install it with Visual Studio or add cmake.exe to PATH.
    exit /b 1
)

set "NINJA=%VS_ROOT%\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja\ninja.exe"
if not exist "%NINJA%" set "NINJA="
if not defined NINJA for /f "delims=" %%i in ('where ninja.exe 2^>nul') do if not defined NINJA set "NINJA=%%i"
if not defined NINJA (
    echo Could not find Ninja. Install the C++ CMake tools with Visual Studio.
    exit /b 1
)

if not exist "%VULKAN_SDK%\Bin\glslc.exe" set "VULKAN_SDK="
if not defined VULKAN_SDK (
    for /f "delims=" %%i in ('dir /b /ad /o-n "C:\VulkanSDK\*" 2^>nul') do (
        if not defined VULKAN_SDK if exist "C:\VulkanSDK\%%i\Bin\glslc.exe" set "VULKAN_SDK=C:\VulkanSDK\%%i"
    )
)
if not defined VULKAN_SDK (
    echo Could not find the Vulkan SDK. Install a current Vulkan SDK with glslc.
    exit /b 1
)
set "PATH=%VULKAN_SDK%\Bin;%PATH%"

call "%VS_ROOT%\Common7\Tools\VsDevCmd.bat" -arch=amd64 -host_arch=amd64
if errorlevel 1 (
    echo Failed to initialize the Visual Studio x64 developer environment.
    exit /b 1
)

set "BUILD_DIR=%REPO_DIR%\build-windows-msvc-vulkan-release"

if exist "%BUILD_DIR%" (
    echo Removing previous build directory: %BUILD_DIR%
    rmdir /s /q "%BUILD_DIR%"
    if exist "%BUILD_DIR%" (
        echo Failed to remove the previous build directory.
        exit /b 1
    )
)

echo Repository: %REPO_DIR%
echo Build directory: %BUILD_DIR%
echo CMake: %CMAKE%
echo Generator: Ninja
echo Vulkan SDK: %VULKAN_SDK%

"%CMAKE%" -S "%REPO_DIR%" -B "%BUILD_DIR%" -G "Ninja" ^
    "-DCMAKE_MAKE_PROGRAM=%NINJA%" ^
    -DCMAKE_BUILD_TYPE=Release ^
    -DGGML_VULKAN=ON ^
    -DLLAMA_BUILD_TESTS=OFF ^
    -DLLAMA_BUILD_EXAMPLES=ON ^
    -DLLAMA_BUILD_TOOLS=ON ^
    -DLLAMA_BUILD_SERVER=ON ^
    -DLLAMA_BUILD_UI=OFF ^
    -DLLAMA_USE_PREBUILT_UI=OFF ^
    -DGGML_NATIVE=OFF
if errorlevel 1 exit /b 1

"%CMAKE%" --build "%BUILD_DIR%" --config Release --parallel
exit /b %errorlevel%
