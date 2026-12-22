@echo off
:: Disable command echoing to keep the console output clean and professional
setlocal enabledelayedexpansion

title PENDRIVE_X AI - Multi-Model Setup
:: Set the title of the console window

color 0B
:: Set the console color scheme: 0 = Black background, B = Light Aqua text

echo.
:: Print a blank line for spacing

echo ========================================================
echo           PENDRIVE_X AI - PORTABLE SETUP
echo ========================================================
echo.
echo    Welcome to PENDRIVE_X AI
echo.
echo    This will download and setup AI models on your USB.
echo.
echo    Features:
echo      * 6 Preset Models (Uncensored + Normal)
echo      * Custom GGUF Model Support
echo      * Dual engine: Ollama or llama.cpp
echo      * Fully Portable
echo.
echo    Recommended: 32GB USB Drive
echo    Internet needed for download.
echo.
echo    Usage:
echo      install.bat                          Interactive setup
echo      install.bat --engine=llamacpp        Use llama.cpp
echo      install.bat --models 1,3 --yes       Non-interactive
echo      install.bat --update-engine          Update engines/UI
echo ========================================================
echo.
:: Display the welcome banner, feature list, and requirements to the user

:: --------------------------------------------------------
:: ARGUMENT PARSING - translate flags to environment variables
:: --------------------------------------------------------
:: Values are forwarded via environment variables so untrusted
:: command-line text is never interpolated into a PowerShell command line.
set "PX_MODELS="
set "PX_ENGINE="
set "PX_CUSTOM_URL="
set "PX_CUSTOM_NAME="
set "PX_QUANT="
set "PX_SEARCH="
set "PX_EMBEDDING_MODEL="
set "PX_UPDATE_ENGINE="
set "PX_YES="
set "PX_HELP="
set "SKIP_PAUSE=0"

:parse
if "%~1"=="" goto :run
set "ARG=%~1"
if /I "!ARG!"=="--yes" goto :arg_yes
if /I "!ARG!"=="-y" goto :arg_yes
if /I "!ARG!"=="-yes" goto :arg_yes
if /I "!ARG!"=="--help" goto :arg_help
if /I "!ARG!"=="-h" goto :arg_help
if /I "!ARG!"=="-help" goto :arg_help
if /I "!ARG!"=="--update-engine" goto :arg_update
if /I "!ARG!"=="--update" goto :arg_update
if /I "!ARG!"=="-updateengine" goto :arg_update
if /I "!ARG!"=="--engine" goto :arg_engine
if /I "!ARG!"=="--models" goto :arg_models
if /I "!ARG!"=="--custom-url" goto :arg_custom_url
if /I "!ARG!"=="--custom-name" goto :arg_custom_name
if /I "!ARG!"=="--quant" goto :arg_quant
if /I "!ARG!"=="--search" goto :arg_search
if /I "!ARG!"=="--embedding-model" goto :arg_embedding

:: Prefix checks use substring expansion so values containing &, | or = are safe.
if /I "!ARG:~0,16!"=="--update-engine=" goto :arg_update_eq
if /I "!ARG:~0,9!"=="--engine=" goto :arg_engine_eq
if /I "!ARG:~0,9!"=="--models=" goto :arg_models_eq
if /I "!ARG:~0,13!"=="--custom-url=" goto :arg_custom_url_eq
if /I "!ARG:~0,14!"=="--custom-name=" goto :arg_custom_name_eq
if /I "!ARG:~0,8!"=="--quant=" goto :arg_quant_eq
if /I "!ARG:~0,9!"=="--search=" goto :arg_search_eq
if /I "!ARG:~0,18!"=="--embedding-model=" goto :arg_embedding_eq

:: Support legacy PowerShell-style flags by mapping them to the same env vars.
if /I "!ARG!"=="-models" goto :arg_models
if /I "!ARG!"=="-engine" goto :arg_engine
if /I "!ARG!"=="-customurl" goto :arg_custom_url
if /I "!ARG!"=="-customname" goto :arg_custom_name
if /I "!ARG!"=="-quant" goto :arg_quant
if /I "!ARG!"=="-search" goto :arg_search
if /I "!ARG!"=="-embeddingmodel" goto :arg_embedding
if /I "!ARG:~0,8!"=="-models=" goto :arg_models_eq_1
if /I "!ARG:~0,8!"=="-engine=" goto :arg_engine_eq_1
if /I "!ARG:~0,11!"=="-customurl=" goto :arg_custom_url_eq_1
if /I "!ARG:~0,12!"=="-customname=" goto :arg_custom_name_eq_1
if /I "!ARG:~0,7!"=="-quant=" goto :arg_quant_eq_1
if /I "!ARG:~0,8!"=="-search=" goto :arg_search_eq_1
if /I "!ARG:~0,16!"=="-embeddingmodel=" goto :arg_embedding_eq_1

echo [WARN] Ignoring unknown option ^(use --help for usage^). 1>&2
shift
goto :parse

:arg_yes
set "PX_YES=1"
set "SKIP_PAUSE=1"
shift
goto :parse

:arg_help
set "PX_HELP=1"
set "SKIP_PAUSE=1"
shift
goto :parse

:arg_update
set "PX_UPDATE_ENGINE=1"
shift
goto :parse

:arg_update_eq
set "VAL=!ARG:~16!"
if /I "!VAL!"=="both" set "VAL=all"
echo !VAL!| findstr /i /x "all ollama anythingllm ui llamacpp llama.cpp llama" >nul
if errorlevel 1 set "VAL=all"
set "PX_UPDATE_ENGINE=1"
if /I not "!VAL!"=="all" set "PX_ENGINE=!VAL!"
shift
goto :parse

:arg_engine
set "PX_ENGINE=%~2"
shift
shift
goto :parse

:arg_models
set "PX_MODELS=%~2"
shift
shift
goto :parse

:arg_custom_url
set "PX_CUSTOM_URL=%~2"
shift
shift
goto :parse

:arg_custom_name
set "PX_CUSTOM_NAME=%~2"
shift
shift
goto :parse

:arg_quant
set "PX_QUANT=%~2"
shift
shift
goto :parse

:arg_search
set "PX_SEARCH=%~2"
shift
shift
goto :parse

:arg_embedding
set "PX_EMBEDDING_MODEL=%~2"
shift
shift
goto :parse

:arg_engine_eq
set "PX_ENGINE=!ARG:~9!"
shift
goto :parse

:arg_engine_eq_1
set "PX_ENGINE=!ARG:~8!"
shift
goto :parse

:arg_models_eq
set "PX_MODELS=!ARG:~9!"
shift
goto :parse

:arg_models_eq_1
set "PX_MODELS=!ARG:~8!"
shift
goto :parse

:arg_custom_url_eq
set "PX_CUSTOM_URL=!ARG:~13!"
shift
goto :parse

:arg_custom_url_eq_1
set "PX_CUSTOM_URL=!ARG:~11!"
shift
goto :parse

:arg_custom_name_eq
set "PX_CUSTOM_NAME=!ARG:~14!"
shift
goto :parse

:arg_custom_name_eq_1
set "PX_CUSTOM_NAME=!ARG:~12!"
shift
goto :parse

:arg_quant_eq
set "PX_QUANT=!ARG:~8!"
shift
goto :parse

:arg_quant_eq_1
set "PX_QUANT=!ARG:~7!"
shift
goto :parse

:arg_search_eq
set "PX_SEARCH=!ARG:~9!"
shift
goto :parse

:arg_search_eq_1
set "PX_SEARCH=!ARG:~8!"
shift
goto :parse

:arg_embedding_eq
set "PX_EMBEDDING_MODEL=!ARG:~18!"
shift
goto :parse

:arg_embedding_eq_1
set "PX_EMBEDDING_MODEL=!ARG:~16!"
shift
goto :parse

:run
if "%SKIP_PAUSE%"=="0" (
    pause
    :: Halt execution and wait for the user to press any key to continue
    echo.
    echo Starting setup...
    timeout /t 2 /nobreak >nul
) else (
    echo.
    echo Starting setup ^(non-interactive^)...
)

:: Inform the user that the automated setup process is beginning
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-core.ps1"
set "EXIT_CODE=%ERRORLEVEL%"

if %EXIT_CODE% neq 0 (
    echo.
    echo ========================================================
    echo           SETUP INCOMPLETE OR ENCOUNTERED ERRORS
    echo ========================================================
    echo.
    echo Setup exited with code %EXIT_CODE%.
    echo Check the error messages above or in installer_data\logs\
    echo You can re-run install.bat to retry failed downloads.
    echo.
    echo ========================================================
    if "%SKIP_PAUSE%"=="0" pause
    exit /b %EXIT_CODE%
)

@REM Signing OFF IMF [Ethen Hunt] Code name ["Bravo Echo 11"]
:: Original author signature/comment
endlocal
exit /b 0
