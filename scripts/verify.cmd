@echo off
setlocal

echo === Nodes ===
kubectl get nodes -o wide

echo.
echo === Pods ===
kubectl get pods -n flask-mongodb -o wide

echo.
echo === Services ===
kubectl get services -n flask-mongodb

echo.
echo === Persistent storage ===
kubectl get pv,pvc -n flask-mongodb

echo.
echo === Deployments and StatefulSets ===
kubectl get deployments,statefulsets -n flask-mongodb

echo.
echo === HPA ===
kubectl get hpa -n flask-mongodb

echo.
echo === Pod metrics (metrics-server must be ready) ===
kubectl top pods -n flask-mongodb
