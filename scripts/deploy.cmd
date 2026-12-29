@echo off
setlocal
pushd "%~dp0.."

echo [1/5] Creating namespace...
kubectl apply -f k8s\00-namespace.yaml
if errorlevel 1 goto :failed

echo [2/5] Creating MongoDB credentials (password input is masked)...
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\create-secret.ps1
if errorlevel 1 goto :failed

echo [3/5] Applying MongoDB storage and configuration...
for %%F in (k8s\01-mongodb-headless-service.yaml k8s\02-mongodb-pv.yaml k8s\03-mongodb-pvc.yaml k8s\04-mongodb-init-configmap.yaml k8s\05-mongodb-statefulset.yaml k8s\06-mongodb-service.yaml) do (
  kubectl apply -f "%%F"
  if errorlevel 1 goto :failed
)

echo [4/5] Applying Flask configuration, Deployment and Service...
for %%F in (k8s\07-flask-configmap.yaml k8s\08-flask-deployment.yaml k8s\09-flask-service.yaml) do (
  kubectl apply -f "%%F"
  if errorlevel 1 goto :failed
)

echo [5/5] Enabling metrics-server and applying HPA...
minikube addons enable metrics-server
if errorlevel 1 goto :failed
kubectl apply -f k8s\10-flask-hpa.yaml
if errorlevel 1 goto :failed

echo.
echo Resources applied. Wait for the MongoDB and Flask pods to become Ready.
popd
exit /b 0

:failed
echo.
echo Deployment stopped because a command failed. Review the error above.
popd
exit /b 1
