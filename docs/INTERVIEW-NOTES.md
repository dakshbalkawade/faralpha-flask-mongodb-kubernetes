# Technical walkthrough notes

Use these notes to understand the implementation before discussing it. They are a study aid, not a script to memorize.

## Request flow

1. A client sends HTTP traffic to `flask-service` on port 5000.
2. Kubernetes Service selects ready Flask Pods using `app: flask-app` labels.
3. Each Flask Pod builds a MongoDB URI using the internal host `mongodb`, database `flask_db`, and the application user's Secret-backed credentials.
4. MongoDB's `ClusterIP` Service routes the TCP connection to the MongoDB StatefulSet Pod.
5. MongoDB authenticates the application user, which only has `readWrite` on `flask_db`.
6. MongoDB writes under `/data/db`, backed by the PVC/PV.

## Why Deployment for Flask?

Flask Pods do not own local state. If one Pod is removed, another ready Pod can serve requests. A Deployment handles the desired replica count and rolling updates, making it the natural controller for a stateless web API.

## Why StatefulSet for MongoDB?

MongoDB is stateful. StatefulSet gives the database Pod a stable ordinal identity (`mongodb-0`) and a stable DNS identity through the headless Service. The database files are on a persistent volume rather than the container's writable layer.

## Why two MongoDB users?

The official image's `MONGO_INITDB_ROOT_USERNAME` and `MONGO_INITDB_ROOT_PASSWORD` create an administrator in the `admin` authentication database. The initialization script then creates `flaskapp` with only `readWrite` on `flask_db`. The Flask app receives only the application credentials. This is better than running application queries with a database superuser.

## What does a Service do?

A Service gives a stable virtual IP and DNS name for a changing set of Pods. The MongoDB Service is `ClusterIP`, so it is cluster-internal. The Flask Service is `NodePort`, and `kubectl port-forward` maps it to localhost for reliable access from Windows with the Docker driver.

## How does cluster DNS work?

CoreDNS publishes service records. The MongoDB Service's full name is `mongodb.flask-mongodb.svc.cluster.local`. Since Flask runs in the same namespace, the short name `mongodb` resolves to the same Service. The headless StatefulSet Service gives the Pod-specific name `mongodb-0.mongodb-headless.flask-mongodb.svc.cluster.local`.

## What are PV and PVC?

A PersistentVolume (PV) represents cluster storage capacity. A PersistentVolumeClaim (PVC) is a workload's request for storage. Here the 2Gi PVC binds to the 2Gi static PV; the MongoDB Pod mounts the claim at `/data/db`. `Retain` avoids automatically discarding the PV data when the claim is removed. `hostPath` is a local Minikube teaching setup, not production-grade shared storage.

## What does the HPA measure?

The HPA controller reads CPU usage from the Metrics API, normally provided by Metrics Server. `averageUtilization: 70` means the average CPU usage target is 70% of the Pods' CPU request. With a 200m request, the threshold is around 140m average CPU per Pod. HPA changes the Deployment replica count between 2 and 5.

## Requests vs limits

- **Request:** scheduler reservation/planning value. Kubernetes uses it when deciding whether a Pod fits on a node.
- **Limit:** upper bound enforced by the container runtime. CPU is throttled above the limit; excessive memory can cause OOM termination.
- **This assignment:** 200m CPU / 250M memory request; 500m CPU / 500M memory limit on both main containers.

## Health checks

- `/healthz` is a liveness check and does not call MongoDB. A database outage should not cause Kubernetes to restart an otherwise live Flask process.
- `/readyz` pings MongoDB. If MongoDB is unavailable, the Flask Pod becomes unready and Kubernetes stops sending Service traffic to it.

## Why a test-only CPU endpoint?

A simple welcome endpoint is too lightweight to reliably exceed the HPA threshold. The bounded `GET /__test/cpu` route generates CPU work only when `ENABLE_TEST_ENDPOINTS=true`, caps each request at four seconds, and returns 404 by default. The test script temporarily enables it and disables it afterward. It must remain disabled outside the controlled HPA demonstration.

## Deliberate limitations

This is a single-node Minikube assessment environment with one MongoDB StatefulSet replica and local `hostPath` storage. It demonstrates the requested Kubernetes primitives, not database high availability, backup/restore, network policies, external secret management, or production-grade persistent disks. Those would be the next steps for a production deployment.
