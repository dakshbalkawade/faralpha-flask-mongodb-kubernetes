# Flask + MongoDB on Kubernetes (FarAlpha Technologies Assessment)

A containerized Flask REST API backed by an authenticated MongoDB database, deployed on a local Minikube Kubernetes cluster. The solution includes a Flask Deployment with two initial replicas, MongoDB StatefulSet and persistent storage, internal database Service/DNS, resource requests and limits, and an HPA targeting 70% CPU utilization (2–5 replicas).

> **Evidence integrity:** the commands and test cases below are reproducible. Do not fill the Results section with expected values. Run the tests on the target machine, save the actual output and screenshots, and then record the observed values.

## 1. Requirements coverage

| Assessment requirement | Implementation |
|---|---|
| Flask `/` endpoint | Returns the required welcome message and current UTC time. |
| Flask `/data` GET/POST | Reads documents and inserts JSON documents in MongoDB. |
| Flask replicas | `Deployment/flask-app` starts at 2 replicas. |
| MongoDB authentication | Official MongoDB image initializes a root user; an init script creates a separate least-privilege `readWrite` user for `flask_db`. |
| MongoDB StatefulSet | `StatefulSet/mongodb`, one database replica for the local assessment. |
| Flask Service | NodePort Service; use `kubectl port-forward` for reliable Windows access with the Minikube Docker driver. |
| MongoDB Service | ClusterIP Service, not published outside the cluster; a headless Service supplies StatefulSet DNS identity. |
| PV/PVC | Static 2Gi hostPath PV and matching PVC. |
| HPA | CPU average utilization target 70%; min 2, max 5. |
| DNS | Flask connects to `mongodb.flask-mongodb.svc.cluster.local` (short name `mongodb` in the same namespace). |
| Resources | Both app and database request `200m` CPU/`250M` memory and limit `500m` CPU/`500M` memory. |
| Testing | Unit tests, CRUD test, persistence check, DNS check and bounded CPU-load HPA test. |
| README evidence | Save actual HPA, pod, metrics and autoscaling screenshots under `docs/screenshots/`. |

## 2. Architecture

```text
Windows host
  |
  +-- Docker Desktop (WSL 2 backend)
        |
        +-- Minikube node (Kubernetes)
              |
              +-- Namespace: flask-mongodb
                    |
                    +-- NodePort Service: flask-service :30080
                    |       |
                    |       +--> Flask Deployment (2–5 Pods)
                    |                 |  / and /data
                    |                 |  readiness/liveness probes
                    |                 |  CPU request 200m, limit 500m
                    |                 |
                    |                 +--> mongodb:27017 (ClusterIP)
                    |                            |
                    |                            +--> MongoDB StatefulSet (1 Pod)
                    |                                  | authentication enabled
                    |                                  +--> PVC (2Gi)
                    |                                         |
                    |                                         +--> PV (hostPath)
                    |
                    +-- HPA (CPU 70%, min 2, max 5)
```

### Network and DNS

Kubernetes DNS publishes Service records in the form `<service>.<namespace>.svc.cluster.local`. Since both workloads are in namespace `flask-mongodb`, Flask can use the short hostname `mongodb`; its fully qualified name is `mongodb.flask-mongodb.svc.cluster.local`. CoreDNS resolves that Service name to the MongoDB ClusterIP, and the Service forwards traffic to the selected MongoDB Pod endpoint. MongoDB is a `ClusterIP` service and has no NodePort or LoadBalancer exposure.

The MongoDB StatefulSet also uses the headless Service `mongodb-headless`. Its stable Pod identity is `mongodb-0.mongodb-headless.flask-mongodb.svc.cluster.local`. This provides the stable network identity expected by a StatefulSet.

### Persistence

The MongoDB container mounts `/data/db` from `mongodb-pvc`. The claim binds to the 2Gi `mongodb-pv`. The PV uses `hostPath: /data/flask-mongodb` on the Minikube node and `persistentVolumeReclaimPolicy: Retain`. This is appropriate for a single-node Minikube exercise; it is **not** a portable, highly available production storage design. Data survives MongoDB Pod replacement while the Minikube node/PV remains. Deleting the Minikube cluster can delete this node-local data.

## 3. Design choices and alternatives

1. **Deployment for Flask, StatefulSet for MongoDB.** Flask instances are stateless and interchangeable, so a Deployment is appropriate. MongoDB needs stable identity and persistent storage, so it uses a StatefulSet and a headless Service. A MongoDB replica set was not added because the assignment asks for a MongoDB StatefulSet and a local single-node cluster; replica-set quorum and multi-volume provisioning would add complexity beyond the stated scope.
2. **Separate app database user.** The MongoDB image creates a root account in `admin`. The initialization script creates `flaskapp` only with `readWrite` on `flask_db`; Flask does not use the root credential. The credentials are supplied through a Kubernetes Secret and are not stored in ConfigMaps or the application image.
3. **ClusterIP for MongoDB; NodePort for Flask.** MongoDB remains private to the cluster. Flask uses NodePort to provide a Kubernetes Service endpoint. For Windows + WSL2 + Minikube's Docker driver, `kubectl port-forward` is the reliable local browser route documented below.
4. **HPA v2 and Metrics Server.** HPA needs the resource metrics API. The deployment script enables Minikube's Metrics Server addon. CPU utilization is measured relative to the container's CPU request, not its CPU limit.
5. **Static hostPath PV for Minikube.** A statically declared PV makes the PV/PVC relationship explicit for the assessment. A cloud or production cluster should use a supported CSI provisioner and a managed storage class instead.
6. **Resource values.** The manifests use the sample values from the assignment: request `200m` CPU and `250M` memory; limit `500m` CPU and `500M` memory. CPU `200m` means 0.2 CPU core; `500m` means 0.5 CPU core. `M` is the decimal SI memory unit.
7. **Dependency versions.** The PDF's Part 1 sample pins date from an older Flask/PyMongo generation. This implementation uses current compatible pins in the container (`Flask 3.1.3`, `PyMongo 4.20.3`) and Python 3.12. This avoids combining an old PyMongo 3.x driver with a modern interpreter. The app API and requested routes remain the same.
8. **Testing endpoint.** `GET /__test/cpu` is a bounded, opt-in CPU workload for demonstrating HPA behavior. It is disabled by default. Enable it only for the load test and disable it immediately after capturing evidence.

## 4. Repository layout

```text
app/                         Flask source, requirements and Dockerfile
k8s/                         Namespace, Services, PV/PVC, StatefulSet,
                             Deployment, ConfigMaps and HPA manifests
mongo-init/                  MongoDB least-privilege app-user init script
scripts/                     Windows CMD/PowerShell deployment and test helpers
tests/                       Flask unit tests (fake Mongo client)
docs/evidence/               Text snapshots captured from the real cluster
docs/screenshots/            Add real screenshots requested by HR
docs/INTERVIEW-NOTES.md      Quick explanation of the design and Kubernetes concepts
compose.yaml                 Optional local Docker Compose environment
.env.example                 Development environment template (copy to .env)
```

## 5. Local application test (optional Part 1 preparation)

The assignment says Part 1 does not need to be submitted. For a quick local container test:

1. Copy `.env.example` to `.env` and replace both sample passwords with long unique values.
2. Run `docker compose up --build -d` from the repository root.
3. Check `docker compose ps` and `docker compose logs -f flask mongodb`.
4. Test `http://localhost:5000/` and the `/data` endpoints.
5. Stop with `docker compose down`. **Do not add `-v`** unless you intentionally want to delete the local MongoDB data volume.

Example requests from Windows CMD:

```cmd
curl.exe http://localhost:5000/
curl.exe -X POST http://localhost:5000/data -H "Content-Type: application/json" -d "{\"sampleKey\":\"sampleValue\"}"
curl.exe http://localhost:5000/data
```

Run unit tests from the repository root (Docker is not required for these tests):

```cmd
py -m pip install -r app\requirements.txt
py -m pip install pytest
py -m pytest -q
```

To save the actual test output to the evidence folder, run `scripts\run-tests.cmd`.

### Optional Part 1 cookie point — Python virtual environment

A Python virtual environment isolates this project's installed packages from the system interpreter and other projects. This prevents dependency-version conflicts, lets each project use its own tested package set, and makes setup reproducible from a requirements file. The Docker image provides an isolated runtime for deployment; a local virtual environment is still useful for development and unit testing.

## 6. Minikube cluster setup (Windows CMD)

Prerequisites: Docker Desktop running with Linux containers; Minikube and kubectl available in CMD; at least 4GB available to Minikube and sufficient free disk space. This solution is designed for the Docker driver.

```cmd
minikube start --driver=docker --cpus=4 --memory=4096 --kubernetes-version=v1.37.4
kubectl config use-context minikube
kubectl get nodes -o wide
kubectl get pods -A
```

Wait until the node is `Ready` before continuing. If Minikube reports that the requested Kubernetes patch is unavailable, use the Minikube-supported default (`minikube start --driver=docker --cpus=4 --memory=4096`) and record the actual output version in the README evidence.

## 7. Build the Flask image

From the repository root in Windows CMD:

```cmd
scripts\build-image.cmd
```

Equivalent commands:

```cmd
docker build --pull -t flask-mongodb-app:1.0.0 app
minikube image load flask-mongodb-app:1.0.0
```

`imagePullPolicy: IfNotPresent` allows Minikube to use the image loaded into its node. This avoids the need for a public registry for local testing.

### Build and push to a container registry

The assessment asks for build/push instructions. To publish the image, substitute your own registry namespace:

```cmd
docker tag flask-mongodb-app:1.0.0 YOUR_DOCKERHUB_USERNAME/flask-mongodb-app:1.0.0
docker login
docker push YOUR_DOCKERHUB_USERNAME/flask-mongodb-app:1.0.0
```

Then update `image:` in `k8s/08-flask-deployment.yaml` to the pushed image name. If the registry repository is private, create an image pull Secret and reference it through `imagePullSecrets`. Never put registry passwords in YAML or source control.

## 8. Deploy Kubernetes resources

The deployment script creates the namespace, prompts for masked database passwords, applies resources in dependency order, enables Metrics Server and applies the HPA:

```cmd
scripts\deploy.cmd
```

The masked password prompt requires at least 16 alphanumeric characters for both root and application passwords (letters and digits only, so Windows command-line argument parsing remains predictable). The script creates/updates the `mongodb-auth` Kubernetes Secret in the `flask-mongodb` namespace. For this local assignment, Kubernetes Secret values are protected from accidental source-control commits, but a production cluster should also enable encryption at rest for Secrets and use an external secret manager.

Wait for the database and API workloads:

```cmd
kubectl rollout status statefulset/mongodb -n flask-mongodb --timeout=300s
kubectl rollout status deployment/flask-app -n flask-mongodb --timeout=300s
kubectl get pods -n flask-mongodb -o wide
kubectl get pv,pvc
kubectl get hpa -n flask-mongodb
kubectl top pods -n flask-mongodb
```

All app Pods should be Ready, MongoDB PVC should be `Bound`, and Metrics Server should eventually provide CPU metrics. `kubectl top` may take a short time after Metrics Server starts.

## 9. Access the Flask Service from Windows

Open a **separate CMD window** and keep this command running:

```cmd
kubectl port-forward -n flask-mongodb svc/flask-service 5000:5000
```

Now use `http://127.0.0.1:5000/` in a browser or CMD. The NodePort Service is also configured on port `30080`; with the Minikube Docker driver on WSL2, `kubectl port-forward` is the preferred host access path. Run `scripts\run-api-smoke-test.cmd` from another CMD window to save actual root/POST/GET responses under `docs\evidence`.

### Test the required routes

```cmd
curl.exe http://127.0.0.1:5000/
curl.exe -X POST http://127.0.0.1:5000/data -H "Content-Type: application/json" -d "{\"sampleKey\":\"sampleValue\"}"
curl.exe http://127.0.0.1:5000/data
```

Expected contract (record actual responses):
- `GET /`: HTTP 200 and the required welcome text with a timestamp.
- `POST /data`: HTTP 201 and `{"status":"Data inserted"}`.
- `GET /data`: HTTP 200 and a JSON array containing the inserted document.

## 10. Verify authentication, DNS and persistence

### Application-level authenticated database use

The Flask Pod receives only the `flaskapp` username/password and connects using `authSource=flask_db`. A successful `/readyz`, POST and GET are evidence that the application can authenticate and perform its permitted database operations.

### DNS resolution

```cmd
kubectl run dns-check --namespace flask-mongodb --rm -i --restart=Never --image=busybox:1.36 -- nslookup mongodb.flask-mongodb.svc.cluster.local
```

The output should resolve the Service name to a cluster IP. MongoDB is not exposed through a public NodePort or LoadBalancer.

### Persistence test

1. Insert a document through `POST /data` and confirm it appears in `GET /data`.
2. Delete only the MongoDB Pod (not the PVC or PV):

```cmd
kubectl delete pod mongodb-0 -n flask-mongodb
kubectl rollout status statefulset/mongodb -n flask-mongodb --timeout=300s
curl.exe http://127.0.0.1:5000/data
```

3. Confirm the previously inserted document is still present. This demonstrates the database data is held on the PVC/PV, not in the disposable Pod filesystem.

## 11. HPA / autoscaling test (required by HR)

The CPU endpoint is disabled in the normal configuration. It accepts a maximum of four seconds of CPU work per request and is only enabled for this bounded assessment test.

**Terminal 1 — enable the test endpoint and wait for the new Pods to become Ready:**

```cmd
kubectl set env deployment/flask-app ENABLE_TEST_ENDPOINTS=true -n flask-mongodb
kubectl rollout status deployment/flask-app -n flask-mongodb --timeout=180s
```

**Terminal 2 — watch HPA changes:**

```cmd
kubectl get hpa flask-hpa -n flask-mongodb --watch
```

**Terminal 3 — start port-forward only after the rollout completes:**

```cmd
kubectl port-forward -n flask-mongodb svc/flask-service 5000:5000
```

**Terminal 4 — generate bounded concurrent load:**

```cmd
py -3.13 scripts\load_test.py --url http://127.0.0.1:5000 --duration 180 --workers 12 --request-seconds 2
```

The tested run completed 619 successful requests in 183.68 seconds with zero HTTP errors and zero network errors. Capture HPA values while the load is active. After the test, immediately disable the endpoint and wait for the rollout:

```cmd
kubectl set env deployment/flask-app ENABLE_TEST_ENDPOINTS=false -n flask-mongodb
kubectl rollout status deployment/flask-app -n flask-mongodb --timeout=180s
```

Do not start port-forward before the endpoint-enabling rollout; a rolling replacement can disconnect a port-forward session attached to an old Pod.

During the test, capture these actual outputs in another terminal:

```cmd
kubectl get hpa flask-hpa -n flask-mongodb
kubectl get deployment flask-app -n flask-mongodb
kubectl get pods -n flask-mongodb -o wide
kubectl top pods -n flask-mongodb
```

The HPA controller samples metrics periodically. It may take a minute or more to react. The load test is expected to push average CPU above the 70% target and cause the Flask Deployment to scale above two replicas, subject to the CPU capacity available to the Minikube VM. If it does not scale, inspect `kubectl describe hpa flask-hpa -n flask-mongodb`, `kubectl top pods -n flask-mongodb`, and `kubectl get events -n flask-mongodb --sort-by=.lastTimestamp`; do not invent a successful scaling result.

**Immediately after testing, disable the test endpoint:**

```cmd
kubectl set env deployment/flask-app ENABLE_TEST_ENDPOINTS=false -n flask-mongodb
kubectl rollout status deployment/flask-app -n flask-mongodb --timeout=180s
```

Then stop the port-forward with `Ctrl+C`. After CPU returns below target, record how the HPA scales back toward the minimum of two replicas. The scale-down stabilization window is 60 seconds, so allow additional time for metrics and stabilization.

## 12. Resource requests and limits

| Workload | CPU request | CPU limit | Memory request | Memory limit |
|---|---:|---:|---:|---:|
| Flask | 200m | 500m | 250M | 500M |
| MongoDB | 200m | 500m | 250M | 500M |

A **request** is the resource amount Kubernetes uses when placing a Pod and calculating scheduling capacity. A **limit** caps the resources a container may consume. CPU above the limit is throttled; memory above the limit can result in the container being terminated (OOMKilled). Requests and limits improve predictable scheduling and reduce the risk that one container starves others.

HPA `averageUtilization: 70` means average CPU consumption is compared against the CPU request. For a 200m request, the target is approximately 140m average CPU per Pod.

## 13. Observed test results (2026-12-29)

The following values were captured from the local Minikube run. Raw text evidence is in `docs/evidence/`; the HPA scale-up screenshot supplied from the test session is in `docs/screenshots/05-hpa-under-load.webp`.

| Test | Observed result | Evidence |
|---|---|---|
| Flask unit tests | 7 passed in 0.79s | `docs/evidence/unit-tests.txt` |
| `GET /` | HTTP 200; welcome message and timestamp returned | `docs/evidence/api-root.txt` |
| `POST /data` | HTTP 201; `Data inserted` | `docs/evidence/api-post.txt` |
| `GET /data` | HTTP 200; inserted sample document returned | `docs/evidence/api-get.txt` |
| CPU load test | 183.68s, 12 workers, 619 successful requests, 0 HTTP errors, 0 network errors | `docs/evidence/load-test-result.txt` |
| HPA scale-up | CPU sample reached 125% against 70% target; replicas increased from 2 to 4 | `docs/evidence/hpa-under-load.txt`; `docs/screenshots/05-hpa-under-load.webp` |
| HPA scale-down | After load, HPA returned to 2 replicas; Deployment events recorded 4 to 2 | `docs/evidence/hpa-after.txt` |
| MongoDB persistence | Sample document returned both before and after deleting/recreating `mongodb-0` | `docs/evidence/persistence.txt` |
| Kubernetes DNS | `mongodb.flask-mongodb.svc.cluster.local` resolved to `10.101.158.251` | `docs/evidence/dns.txt` |
| Storage | 2Gi PV and PVC both Bound | `docs/evidence/storage.txt` |
| Final workload health | Flask 2/2 Ready; MongoDB 1/1 Ready; no restarts at final capture | `docs/evidence/final-verification-summary.txt` |

### Autoscaling evidence

The HPA was configured for a 70% average CPU utilization target with a minimum of 2 and maximum of 5 replicas. During the bounded load test, the HPA watcher showed CPU at 125% and the Deployment scaled from 2 to 4 replicas. After load stopped, CPU dropped and the HPA returned to 2 replicas. The load generator completed 619 successful requests with no HTTP or network errors. The test endpoint was then disabled (`ENABLE_TEST_ENDPOINTS=false`) and the Flask Deployment rolled out successfully.

### Screenshot checklist

- [x] `05-hpa-under-load.webp` — actual HPA watcher screenshot showing CPU 125% and replica count reaching 4.
- [ ] `01-kubernetes-pods.png` — optional additional screenshot of final Ready Pods.
- [ ] `02-services-storage.png` — optional additional screenshot of Services and Bound PV/PVC.
- [ ] `03-api-crud.png` — optional additional screenshot of successful API calls.
- [ ] `06-hpa-after.png` — optional screenshot of HPA returned to 2 replicas.

The HPA screenshot above is the autoscaling screenshot explicitly requested by HR. Add the optional screenshots if time permits.

## 14. Troubleshooting checklist

- **ImagePullBackOff:** confirm `minikube image load flask-mongodb-app:1.0.0` completed and image name matches the Deployment.
- **MongoDB Pod not Ready:** inspect `kubectl logs mongodb-0 -n flask-mongodb` and `kubectl describe pod mongodb-0 -n flask-mongodb`. Check that the Secret exists and the PVC is Bound.
- **Init user script did not run:** MongoDB init scripts run only when `/data/db` is empty. If a previous incomplete attempt initialized the PVC, inspect the logs and correct the user manually or intentionally reset the lab volume after backing up anything important.
- **PVC Pending:** verify `kubectl get pv,pvc` and check `storageClassName: manual` and `volumeName: mongodb-pv` match exactly.
- **HPA shows `<unknown>`:** wait for Metrics Server, then check `kubectl get apiservices v1beta1.metrics.k8s.io` and `kubectl top pods -n flask-mongodb`.
- **HPA does not scale:** check the CPU load generator returns successful requests, the test endpoint is enabled, and CPU metrics exceed 70% of request. `kubectl describe hpa` reports scaling events and metric errors.
- **Local browser cannot reach NodePort:** use the documented `kubectl port-forward` command.

## 15. Clean-up (only when finished)

To stop the cluster but keep its configuration and data:

```cmd
minikube stop
```

To delete the entire local cluster and its node-local hostPath data (destructive):

```cmd
minikube delete
```

Do not run `minikube delete` until the assignment evidence and any database data you need have been saved.

## References

- Kubernetes HPA: https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/
- Kubernetes StatefulSets: https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/
- Kubernetes Services and DNS: https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/
- Kubernetes Persistent Volumes: https://kubernetes.io/docs/concepts/storage/persistent-volumes/
- MongoDB official Docker image: https://hub.docker.com/_/mongo
- Minikube with WSL 2 Docker driver: https://minikube.sigs.k8s.io/docs/tutorials/wsl_docker_driver/
