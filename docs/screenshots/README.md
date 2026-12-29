# Screenshots

`05-hpa-under-load.webp` is the real HPA watcher screenshot supplied from the local test session. It shows CPU at 125% of the 70% target and replicas reaching 4 (minimum 2, maximum 5).

Additional screenshots can be captured from the actual Windows CMD session with Win+Shift+S if desired:
- `01-kubernetes-pods.png` — Flask 2/2 and MongoDB 1/1 Ready.
- `02-services-storage.png` — Services plus PV/PVC Bound.
- `03-api-crud.png` — successful Flask POST and GET.
- `06-hpa-after.png` — HPA returned to 2 replicas after load.
