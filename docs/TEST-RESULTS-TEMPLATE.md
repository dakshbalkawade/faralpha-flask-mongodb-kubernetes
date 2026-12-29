# Test Evidence Log

Fill this file using observed output from the target Windows machine. Never paste expected values as if they were observed.

| Date/time (IST) | Test | Command / scenario | Observed result | Screenshot / output path |
|---|---|---|---|---|
| Pending | Flask unit tests | `py -m pytest -q` | Not run | `docs/evidence/unit-tests.txt` |
| Pending | Flask `/` | `curl.exe http://127.0.0.1:5000/` | Not run | `docs/evidence/api-root.txt` |
| Pending | MongoDB CRUD | POST then GET `/data` | Not run | `docs/evidence/api-crud.txt` |
| Pending | PVC persistence | Delete MongoDB Pod, then GET `/data` | Not run | `docs/evidence/persistence.txt` |
| Pending | DNS | `nslookup mongodb.flask-mongodb.svc.cluster.local` in cluster | Not run | `docs/evidence/dns.txt` |
| Pending | HPA | CPU load test | Not run | `docs/evidence/hpa-under-load.txt` |
