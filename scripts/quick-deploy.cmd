@echo off
setlocal EnableExtensions
pushd "%~dp0.."
if not exist docs\evidence mkdir docs\evidence

echo ==================================================
echo FarAlpha quick validation and deployment
echo ==================================================

echo [1/6] Checking Minikube node...
kubectl get nodes
if errorlevel 1 goto :failed

echo [2/6] Installing local test dependencies with Python 3.13...
py -3.13 -m pip install -r app\requirements.txt pytest
if errorlevel 1 goto :failed

echo [3/6] Running Flask unit tests...
py -3.13 -m pytest -q > docs\evidence\unit-tests.txt 2>&1
type docs\evidence\unit-tests.txt
if errorlevel 1 goto :failed

echo [4/6] Building Flask image and loading it into Minikube...
call scripts\build-image.cmd
if errorlevel 1 goto :failed

echo [5/6] Deploying MongoDB, storage, Flask and HPA...
call scripts\deploy.cmd
if errorlevel 1 goto :failed

echo [6/6] Waiting for workloads...
kubectl rollout status statefulset/mongodb -n flask-mongodb --timeout=240s
if errorlevel 1 goto :diagnostics
kubectl rollout status deployment/flask-app -n flask-mongodb --timeout=240s
if errorlevel 1 goto :diagnostics

kubectl get pods -n flask-mongodb -o wide > docs\evidence\pods.txt
kubectl get services -n flask-mongodb > docs\evidence\services.txt
kubectl get pv,pvc -n flask-mongodb > docs\evidence\storage.txt
kubectl get hpa -n flask-mongodb > docs\evidence\hpa-before.txt
kubectl get nodes -o wide > docs\evidence\nodes.txt

echo.
echo BASE DEPLOYMENT COMPLETE. Actual output saved in docs\evidence.
echo Next: open a second CMD, run the port-forward command, then run scripts\run-api-smoke-test.cmd.
echo kubectl port-forward -n flask-mongodb svc/flask-service 5000:5000
popd
exit /b 0

:diagnostics
echo Workload did not become Ready. Capturing diagnostics...
kubectl get pods -n flask-mongodb -o wide > docs\evidence\pods-failed.txt
kubectl get events -n flask-mongodb --sort-by=.lastTimestamp > docs\evidence\events-failed.txt
kubectl describe pods -n flask-mongodb > docs\evidence\pods-describe-failed.txt
:failed
echo.
echo STOPPED: a command failed. Review the output and docs\evidence before retrying.
popd
exit /b 1
