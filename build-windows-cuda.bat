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

if not exist "%CUDA_PATH%\bin\nvcc.exe" set "CUDA_PATH="
if not defined CUDA_PATH (
    call :find_cuda_path
    if errorlevel 1 exit /b 1
)
if "%CUDA_PATH:~-1%"=="\" set "CUDA_PATH=%CUDA_PATH:~0,-1%"
set "CUDA_VERSION="
for /f "tokens=5" %%i in ('"%CUDA_PATH%\bin\nvcc.exe" --version') do set "CUDA_VERSION=%%i"
set "CUDA_VERSION=%CUDA_VERSION:,=%"
set "CUDA_VERSION=%CUDA_VERSION:.=_%"
if not defined CUDA_VERSION (
    echo Could not determine the CUDA Toolkit version from nvcc.exe.
    exit /b 1
)
set "CUDA_PATH_V%CUDA_VERSION%=%CUDA_PATH%"

nvidia-smi -L >nul 2>nul
if errorlevel 1 (
    set "CUDA_ARCH_FLAG="
    echo No NVIDIA GPU detected; using the default CUDA architecture set.
) else (
    set "CUDA_ARCH_FLAG=-DCMAKE_CUDA_ARCHITECTURES=native"
    echo Detected NVIDIA GPU; using its native CUDA architecture.
)

call "%VS_ROOT%\Common7\Tools\VsDevCmd.bat" -arch=amd64 -host_arch=amd64
if errorlevel 1 (
    echo Failed to initialize the Visual Studio x64 developer environment.
    exit /b 1
)

set "BUILD_DIR=%REPO_DIR%\build-windows-msvc-cuda-release"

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
echo Generator: %GENERATOR%

"%CMAKE%" -S "%REPO_DIR%" -B "%BUILD_DIR%" -G "%GENERATOR%" -A x64 ^
    -DCMAKE_BUILD_TYPE=Release %CUDA_ARCH_FLAG% ^
    "-DCMAKE_VS_GLOBALS=CudaToolkitDir=%CUDA_PATH%" ^
    -DGGML_CUDA=ON ^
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

:find_cuda_path
set "CUDA_COMPILER="
for /f "delims=" %%i in ('where nvcc.exe 2^>nul') do if not defined CUDA_COMPILER set "CUDA_COMPILER=%%i"
if not defined CUDA_COMPILER (
    echo Could not find nvcc.exe. Install the CUDA Toolkit and ensure nvcc.exe is on PATH.
    exit /b 1
)
for %%i in ("%CUDA_COMPILER%") do set "CUDA_BIN=%%~dpi"
set "CUDA_PATH=%CUDA_BIN:~0,-4%"
if not exist "%CUDA_PATH%\bin\nvcc.exe" (
    echo Could not determine the CUDA Toolkit directory from nvcc.exe.
    exit /b 1
)
exit /b 0
