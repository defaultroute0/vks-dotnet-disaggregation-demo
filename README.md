# VKS .NET Application Disaggregation Demo

A proof-of-concept demonstrating how to disaggregate legacy .NET applications from shared IIS infrastructure using VMware Kubernetes Service (VKS) with Windows and Linux node pools.

## The Problem

Many organisations have 10-15+ legacy .NET Framework applications running on a single Windows Server with shared IIS. This creates significant operational risk:

- **Patch anxiety**: Every IIS or Windows update affects all applications simultaneously
- **Coordinated maintenance windows**: All teams must be available for any infrastructure change
- **Blast radius**: One misconfigured app can impact all others
- **Version lock-in**: All apps must be compatible with the same IIS/.NET version
- **No independent scaling**: Can't scale one app without over-provisioning for all

## The Solution

Containerise each application and deploy to Kubernetes, giving each app:

- Its own container image with specific .NET and IIS versions
- Independent deployment lifecycle
- Isolated resource allocation
- Separate patching schedule
- Individual scaling

## Architecture

```
VKS Guest Cluster
├── Windows Node Pool
│   ├── app-legacy-crm (Namespace)
│   │   └── .NET Framework 4.8 application
│   └── app-legacy-inventory (Namespace)
│       └── .NET Framework 4.7.2 application
└── Linux Node Pool
    └── app-modern-api (Namespace)
        └── .NET 8 application (modernisation path)
```

## What's Included

| File | Purpose |
|------|---------|
| `manifests/app-legacy-crm.yaml` | CRM app - .NET Framework 4.8 on Windows |
| `manifests/app-legacy-inventory.yaml` | Inventory app - .NET Framework 4.7.2 on Windows |
| `manifests/app-modern-api.yaml` | Modern API - .NET 8 on Linux |
| `scripts/deploy.sh` | Deploy all applications |
| `scripts/verify-demo.sh` | Verify deployment and show app differences |
| `scripts/demo-patching.sh` | Interactive patching demonstration |
| `docs/demo-commands.md` | Copy/paste commands for live demos |

## Prerequisites

- VKS cluster with:
  - Windows node pool (Windows Server 2022 / LTSC2022)
  - Linux node pool
- `kubectl` configured to access the cluster
- Bash shell

### Verify your cluster

```bash
# Check Windows nodes are ready
kubectl get nodes -l kubernetes.io/os=windows

# Check Linux nodes are ready  
kubectl get nodes -l kubernetes.io/os=linux
```

## Quick Start

```bash
# Clone the repo
git clone https://github.com/yourorg/vks-dotnet-disaggregation-demo.git
cd vks-dotnet-disaggregation-demo

# Deploy all applications
./scripts/deploy.sh

# Wait for pods (Windows containers take 2-5 minutes on first pull)
kubectl get pods -A -w

# Verify deployment
./scripts/verify-demo.sh
```

## Demo Scenarios

### 1. Independent Patching (Key Demo)

This demonstrates the core value proposition: patching one application without affecting others.

```bash
./scripts/demo-patching.sh
```

The script walks through:
1. Current state - all apps running
2. Simulated security bulletin
3. Patch CRM only - new base image
4. Verify Inventory and API were untouched
5. Instant rollback if needed

**The money shot**: After patching, CRM pods show new image/recent restart while Inventory and API pods are completely unchanged.

### 2. Version Differences

Show that each app runs its own .NET version:

```bash
kubectl get deployments -A -o custom-columns=\
'APP:.metadata.name,VERSION:.metadata.labels.version,FRAMEWORK:.metadata.labels.framework'
```

Output:
```
APP                    VERSION   FRAMEWORK
legacy-crm-web         2.1.4     dotnet-framework-4.8
legacy-inventory-web   1.8.2     dotnet-framework-4.7.2
modern-api             3.2.0     dotnet-8.0
```

### 3. Resource Isolation

Each namespace has resource quotas preventing one app from starving others:

```bash
kubectl describe resourcequota -n app-legacy-crm
kubectl describe resourcequota -n app-legacy-inventory
```

### 4. Independent Scaling

Scale one app without affecting others:

```bash
# Scale inventory for peak warehouse season
kubectl scale deployment/legacy-inventory-web --replicas=4 -n app-legacy-inventory

# CRM and API unchanged
kubectl get pods -A | grep -E "crm|inventory|api"

# Scale back
kubectl scale deployment/legacy-inventory-web --replicas=2 -n app-legacy-inventory
```

### 5. Mixed Workloads (Modernisation Path)

Show Windows and Linux workloads in the same cluster:

```bash
kubectl get pods -A -o wide | grep -E "crm|inventory|api"
```

Legacy apps run on Windows nodes, modern apps on Linux nodes. This enables gradual modernisation - migrate apps to .NET 8 / Linux as time permits.

## Application Details

| Application | Version | Framework | OS | Team | Use Case |
|-------------|---------|-----------|-----|------|----------|
| Legacy CRM | 2.1.4 | .NET Framework 4.8 | Windows | CRM Team | Customer-facing, high priority patching |
| Legacy Inventory | 1.8.2 | .NET Framework 4.7.2 | Windows | Warehouse Team | Internal, can defer patching |
| Modern API | 3.2.0 | .NET 8.0 | Linux | Platform Team | New development, cloud-native |

## Talking Points for Customer Demo

### Before (Shared IIS)

- "Microsoft releases a security patch"
- "You schedule a maintenance window for ALL 15 applications"
- "All teams must be available and ready to rollback"
- "You patch IIS and pray nothing breaks"
- "If something breaks, you restore the entire server"

### After (Containerised on VKS)

- "Microsoft releases a security patch"
- "You rebuild CRM's container image with the patched base"
- "You deploy CRM - takes 2 minutes, zero downtime"
- "Inventory and the other 13 apps? Completely untouched"
- "Bad patch? Rollback in 10 seconds with `kubectl rollout undo`"
- "Inventory team patches next month on their own schedule"

### Key Benefits

1. **Independent Lifecycles**: Each app patches, scales, and deploys independently
2. **Reduced Risk**: Blast radius limited to single application
3. **No Coordination**: Teams operate on their own schedules
4. **Instant Rollback**: Bad deployment? One command to revert
5. **Gradual Modernisation**: Migrate apps to Linux/.NET 8 over time
6. **Leverages Existing Investment**: VKS runs on existing vSphere infrastructure

## Network Configuration

Each application is exposed via LoadBalancer service. After deployment:

```bash
kubectl get svc -A | grep LoadBalancer
```

For production, you may want to:
- Use an Ingress controller for path-based routing
- Configure TLS termination
- Integrate with existing F5/NSX load balancers

## Customisation

### Using Your Own Images

Replace the Microsoft sample images with your own:

```yaml
# In manifests/app-legacy-crm.yaml
containers:
- name: crm-web
  image: your-registry.com/crm-app:2.1.4
```

### Adjusting Resources

Modify resource requests/limits in each manifest:

```yaml
resources:
  requests:
    memory: "512Mi"
    cpu: "250m"
  limits:
    memory: "1Gi"
    cpu: "500m"
```

### Adding More Applications

Copy an existing manifest and modify:

```bash
cp manifests/app-legacy-crm.yaml manifests/app-legacy-billing.yaml
# Edit namespace, deployment name, labels, image
```

## Cleanup

```bash
kubectl delete -f manifests/
```

## Troubleshooting

### Windows pods stuck in ContainerCreating

Windows container images are large (4-8GB). First pull takes time.

```bash
# Check pull progress
kubectl describe pod <pod-name> -n <namespace>
```

### Pods not scheduling to Windows nodes

Verify node selector and node labels:

```bash
# Check pod spec
kubectl get pod <pod-name> -n <namespace> -o jsonpath='{.spec.nodeSelector}'

# Check node labels
kubectl get nodes --show-labels | grep windows
```

### LoadBalancer stuck in Pending

Verify your VKS cluster has a load balancer provider (NSX-T, MetalLB, etc.):

```bash
kubectl describe svc <service-name> -n <namespace>
```

If no LB provider, switch to NodePort:

```yaml
spec:
  type: NodePort  # instead of LoadBalancer
```

## Contributing

This is a demo/POC repository. Feel free to fork and adapt for your environment.

## License

MIT
