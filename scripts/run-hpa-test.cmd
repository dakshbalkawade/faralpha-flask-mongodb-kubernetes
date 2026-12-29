@echo off
setlocal
pushd "%~dp0.."
if not exist docs\evidence mkdir docs\evidence
set TEST_EXIT=1

echo This script requires a separate terminal already running:
echo kubectl port-forward -n flask-mongodb svc/flask-service 5000:5000
pause

echo Enabling the bounded CPU test endpoint...
kubectl set env deployment/flask-app ENABLE_TEST_ENDPOINTS=true -n flask-mongodb
if errorlevel 1 goto :disable
kubectl rollout status deployment/flask-app -n flask-mongodb --timeout=180s
if errorlevel 1 goto :disable

echo Starting a 180-second, 12-worker CPU test...
py scripts\load_test.py --url http://127.0.0.1:5000 --duration 180 --workers 12 --request-seconds 2 > docs\evidence\load-test-result.txt 2>&1
set TEST_EXIT=%ERRORLEVEL%
type docs\evidence\load-test-result.txt

echo Saving the observed post-load status...
kubectl get hpa flask-hpa -n flask-mongodb > docs\evidence\hpa-after-load.txt
kubectl get deployment flask-app -n flask-mongodb > docs\evidence\deployment-after-load.txt
kubectl top pods -n flask-mongodb > docs\evidence\pod-metrics-after-load.txt

:disable
echo Disabling the CPU test endpoint...
kubectl set env deployment/flask-app ENABLE_TEST_ENDPOINTS=false -n flask-mongodb
kubectl rollout status deployment/flask-app -n flask-mongodb --timeout=180s

echo HPA test complete. Capture a screenshot of the observed scale-up before the load ends.
popd
exit /b %TEST_EXIT%
