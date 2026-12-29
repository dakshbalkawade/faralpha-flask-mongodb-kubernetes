# Evidence files

The files in this folder record the observed local Minikube run on 29 December 2026. They are based on the terminal output supplied from the running Windows machine. `final-verification.txt` is the full command capture created on that machine; `final-verification-summary.txt` is a concise summary of its verified values.

Key results:
- `unit-tests.txt`: 7 unit tests passed.
- `api-root.txt`, `api-post.txt`, `api-get.txt`: GET / (200), POST /data (201), GET /data (200).
- `load-test-result.txt`: 619 successful requests, zero HTTP/network errors.
- `hpa-under-load.txt` and `hpa-deployment-events.txt`: observed CPU increase to 125% and scale-up from 2 to 4 replicas.
- `hpa-after.txt`: HPA returned to 2 replicas after load.
- `persistence.txt`: sample document remained after MongoDB Pod restart.
- `dns.txt`: MongoDB Service FQDN resolved to ClusterIP 10.101.158.251.
- `storage.txt`: PV and PVC Bound.

The raw final verification transcript remains on the user's machine as `final-verification.txt`; keep it when overlaying this package on the existing project folder.
