# Build-time validation performed in the authoring workspace

The following checks were executed while assembling this project:

- Python source syntax compilation (`py_compile`) passed for `app/app.py`, `tests/test_app.py`, and `scripts/load_test.py`.
- All 11 Kubernetes YAML manifests parsed successfully with PyYAML.
- Cross-file checks confirmed the namespace/workload/PV/PVC/HPA objects, Flask initial replica count 2, HPA minimum 2 / maximum 5 / CPU target 70%, and the specified CPU/memory requests and limits on Flask and MongoDB containers.

The authoring workspace did not have Docker, Minikube, or kubectl installed, and its package installation environment could not reach PyPI. Therefore the Docker image build, Flask unit-test execution, cluster apply, database authentication, persistence test, DNS test, and live HPA test have **not** been run here. Run the provided scripts on the Windows machine and replace the `Pending` entries in the Test Results section with observed outputs. Do not report these environment-dependent tests as passed until they have actually passed.
