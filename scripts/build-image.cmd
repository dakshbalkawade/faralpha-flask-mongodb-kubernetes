@echo off
setlocal
pushd "%~dp0.."

docker build --pull -t flask-mongodb-app:1.0.0 app
if errorlevel 1 goto :failed
minikube image load flask-mongodb-app:1.0.0
if errorlevel 1 goto :failed

echo Local image built and loaded into Minikube.
popd
exit /b 0
:failed
echo Image build/load failed. Review the output above.
popd
exit /b 1
