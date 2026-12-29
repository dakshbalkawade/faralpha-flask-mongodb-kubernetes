@echo off
setlocal
pushd "%~dp0.."
if not exist docs\evidence mkdir docs\evidence
py -m pytest -q > docs\evidence\unit-tests.txt 2>&1
set TEST_EXIT=%ERRORLEVEL%
type docs\evidence\unit-tests.txt
if not "%TEST_EXIT%"=="0" echo Unit tests failed. Review docs\evidence\unit-tests.txt.
popd
exit /b %TEST_EXIT%
