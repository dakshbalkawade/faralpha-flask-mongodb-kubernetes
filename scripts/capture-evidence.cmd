@echo off
setlocal
pushd "%~dp0.."
if not exist docs\evidence mkdir docs\evidence

kubectl get nodes -o wide > docs\evidence\nodes.txt
kubectl get pods -n flask-mongodb -o wide > docs\evidence\pods.txt
kubectl get services -n flask-mongodb > docs\evidence\services.txt
kubectl get pv,pvc > docs\evidence\storage.txt
kubectl get hpa -n flask-mongodb > docs\evidence\hpa.txt
kubectl top pods -n flask-mongodb > docs\evidence\pod-metrics.txt

echo Text evidence saved under docs\evidence.
echo Also capture real terminal screenshots with Win+Shift+S and save them under docs\screenshots.
popd
