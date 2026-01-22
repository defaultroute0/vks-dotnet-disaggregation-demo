#!/bin/bash
# Quick deploy script for the demo apps

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
MANIFESTS_DIR="$REPO_ROOT/manifests"

echo "Deploying .NET Disaggregation Demo Apps..."
echo ""

# Check cluster connectivity
echo "Checking cluster connectivity..."
kubectl cluster-info > /dev/null 2>&1 || { echo "ERROR: Cannot connect to cluster. Check your kubeconfig."; exit 1; }

# Check for Windows nodes
echo "Checking for Windows nodes..."
WIN_NODES=$(kubectl get nodes -l kubernetes.io/os=windows --no-headers 2>/dev/null | wc -l)
if [ "$WIN_NODES" -eq 0 ]; then
    echo "WARNING: No Windows nodes found. Legacy apps will not schedule."
fi

# Deploy apps
echo ""
echo "Deploying Legacy CRM app..."
kubectl apply -f "$MANIFESTS_DIR/app-legacy-crm.yaml"

echo "Deploying Legacy Inventory app..."
kubectl apply -f "$MANIFESTS_DIR/app-legacy-inventory.yaml"

echo "Deploying Modern API app..."
kubectl apply -f "$MANIFESTS_DIR/app-modern-api.yaml"

echo ""
echo "Waiting for pods to start..."
echo "(Windows containers take 2-5 minutes on first pull)"
echo ""

# Wait and show status
sleep 10
kubectl get pods -A -l environment=demo 2>/dev/null || kubectl get pods -A

echo ""
echo "Getting service endpoints..."
kubectl get svc -A | grep -E "NAME|LoadBalancer"

echo ""
echo "=============================================="
echo "Deployment complete!"
echo ""
echo "Next steps:"
echo "1. Wait for all pods to show Running status"
echo "2. Note the EXTERNAL-IP for each service"
echo "3. Access apps in browser at those IPs"
echo "=============================================="
