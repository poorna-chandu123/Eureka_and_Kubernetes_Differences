# Local Banking V2 — replacement instructions

1. Extract this ZIP into the existing repository root (where pom.xml and compose.v2.yml are located). Replace the three Jenkinsfiles and the kubernetes-setup folder files. Keep the new v2-local-deploy.ps1 helper in that folder. Commit/push all changes to the branch used by Jenkins.
2. Start Docker Desktop, ensure Kubernetes is Ready, and start host MySQL. Keep the current context docker-desktop. Run only one V2 Jenkins job at a time; disableConcurrentBuilds protects each job individually, not all three together.
3. Run CI/CD first. It keeps Maven verification, Compose build and existing image tags. It imports all six images into the node and checks the imported digests. It applies namespace and Services, then each Deployment in order, waiting up to 600 seconds per service. A digest annotation is inserted into the applied Pod template so a new image triggers one rollout without an extra restart. The YAML files on disk are not modified by the helper.
4. Check all six Pods are Running and Ready and review the verified image messages. Test login, customer and account operations via your existing port-forward commands. TCP probes check ports only, not full business functionality.
5. Run STOP and verify no Pods remain. Run START and verify all six return sequentially. START does not build or import images; run CI/CD to deploy new code.

## Important decisions and limitations
- Recreate avoids old/new Pod overlap during normal Deployment updates but causes downtime. Startup probes allow about five minutes; the rollout wait is ten minutes per service. Sequential startup reduces peak startup pressure, not steady-state memory usage.
- The helper targets the tested Windows PowerShell / Docker Desktop single-node linux/amd64 setup. It expects Docker inspect to report the image manifest/index digest as in your test. It fails on mismatches instead of silently deploying stale code.
- No new Jenkins plugin, external registry, image tag, Java change, Dockerfile change or AWS/V1 change. The original Service YAMLs and namespace are unchanged. Historical phase1 notes are retained for reference; follow this guide for current operation.
- Static validation only: YAML parsed and compared with originals; actual Jenkins, Docker and Kubernetes execution must be tested on your laptop. Do not run START/STOP concurrently with CI/CD. If a job fails, inspect the first failed stage; do not reset Kubernetes.
