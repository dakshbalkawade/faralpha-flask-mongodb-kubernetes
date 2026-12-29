@echo off
setlocal
pushd "%~dp0.."
if not exist docs\evidence mkdir docs\evidence

echo Testing the Flask root endpoint...
curl.exe -sS -i http://127.0.0.1:5000/ > docs\evidence\api-root.txt
if errorlevel 1 goto :failed

echo Testing POST /data...
curl.exe -sS -i -X POST http://127.0.0.1:5000/data -H "Content-Type: application/json" -d "{\"sampleKey\":\"sampleValue\",\"source\":\"FarAlpha-assignment-test\"}" > docs\evidence\api-post.txt
if errorlevel 1 goto :failed

echo Testing GET /data...
curl.exe -sS -i http://127.0.0.1:5000/data > docs\evidence\api-get.txt
if errorlevel 1 goto :failed

type docs\evidence\api-root.txt
type docs\evidence\api-post.txt
type docs\evidence\api-get.txt
echo API outputs saved under docs\evidence.
popd
exit /b 0
:failed
echo API smoke test failed. Confirm kubectl port-forward is running.
popd
exit /b 1
