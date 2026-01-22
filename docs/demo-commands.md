# VKS .NET Disaggregation Demo - Quick Commands
# Copy/paste these during your demo

# =============================================================================
# DEPLOYMENT
# =============================================================================

# From repo root:
kubectl apply -f manifests/app-legacy-crm.yaml
kubectl apply -f manifests/app-legacy-inventory.yaml
kubectl apply -f manifests/app-modern-api.yaml

# Or use the deploy script:
./scripts/deploy.sh

# Watch pods come up (Ctrl+C to exit)
kubectl get pods -A -w

# =============================================================================
# SHOW VERSION DIFFERENCES
# =============================================================================

# Show all app versions at a glance
kubectl get deployments -A -l environment=demo -o custom-columns=\
'APP:.metadata.name,NAMESPACE:.metadata.namespace,VERSION:.metadata.labels.version,FRAMEWORK:.metadata.labels.framework'

# Show version labels on pods
kubectl get pods -A -L version,framework

# Show configmaps with app metadata
kubectl get configmap crm-config -n app-legacy-crm -o yaml
kubectl get configmap inventory-config -n app-legacy-inventory -o yaml
kubectl get configmap api-config -n app-modern-api -o yaml

# =============================================================================
# SHOW ISOLATION
# =============================================================================

# Each app in its own namespace
kubectl get namespaces -l environment=demo

# Resources per namespace
kubectl get all -n app-legacy-crm
kubectl get all -n app-legacy-inventory
kubectl get all -n app-modern-api

# Resource quotas (blast radius protection)
kubectl describe resourcequota -n app-legacy-crm
kubectl describe resourcequota -n app-legacy-inventory

# =============================================================================
# SHOW WINDOWS vs LINUX NODE PLACEMENT
# =============================================================================

# Which pods are on which nodes
kubectl get pods -A -o wide | grep -E "app-legacy|app-modern"

# Verify Windows pods on Windows nodes
kubectl get pods -n app-legacy-crm -o custom-columns=POD:.metadata.name,NODE:.spec.nodeName

# Verify Linux pods on Linux nodes  
kubectl get pods -n app-modern-api -o custom-columns=POD:.metadata.name,NODE:.spec.nodeName

# =============================================================================
# DEMO: INDEPENDENT IIS/WINDOWS PATCHING (KEY SCENARIO)
# =============================================================================
# 
# NARRATION: "This is the scenario you deal with today. Microsoft releases a 
# security patch for IIS or Windows Server. Currently, you patch the shared 
# server and all 15 apps are affected. Let's see how this works with containers."
#

# Step 1: Show current state - note pod names, ages, and image versions
echo "=== BEFORE PATCH: Current state of all apps ==="
kubectl get pods -A -o custom-columns='NAMESPACE:.metadata.namespace,POD:.metadata.name,IMAGE:.spec.containers[0].image,AGE:.metadata.creationTimestamp' | grep -E "crm|inventory|api|NAMESPACE"

# Step 2: Show which Windows base image each app is running
echo ""
echo "=== Current container images ==="
echo "CRM:       $(kubectl get deployment legacy-crm-web -n app-legacy-crm -o jsonpath='{.spec.template.spec.containers[0].image}')"
echo "Inventory: $(kubectl get deployment legacy-inventory-web -n app-legacy-inventory -o jsonpath='{.spec.template.spec.containers[0].image}')"
echo "API:       $(kubectl get deployment modern-api -n app-modern-api -o jsonpath='{.spec.template.spec.containers[0].image}')"

# Step 3: PATCH JUST THE CRM APP
# 
# NARRATION: "A security bulletin comes out. We need to patch CRM, which is 
# customer-facing. Inventory can wait until the maintenance window next month.
# Watch what happens - I'm updating CRM to a patched base image."
#
echo ""
echo "=== APPLYING WINDOWS PATCH TO CRM ONLY ==="
kubectl set image deployment/legacy-crm-web \
  crm-web=mcr.microsoft.com/dotnet/framework/samples:wcfservice-windowsservercore-ltsc2022 \
  -n app-legacy-crm

# Step 4: Watch the rollout - ONLY CRM pods restart
echo ""
echo "=== WATCHING ROLLOUT - Only CRM pods should restart ==="
kubectl rollout status deployment/legacy-crm-web -n app-legacy-crm

# Step 5: Show the result
echo ""
echo "=== AFTER PATCH: Compare pod ages ==="
kubectl get pods -A -o custom-columns='NAMESPACE:.metadata.namespace,POD:.metadata.name,AGE:.status.startTime,RESTARTS:.status.containerStatuses[0].restartCount' | grep -E "crm|inventory|api|NAMESPACE"

# NARRATION: "Look at the AGE column. CRM pods are seconds old - they just 
# restarted with the patched image. Inventory and API pods still show the 
# original age - they were completely untouched. 
#
# In your current world, this patch would have required a maintenance window 
# for all 15 applications. Here, we patched one app in production with zero 
# impact to the others."

# Step 6: Verify the other apps were NOT affected
echo ""
echo "=== VERIFICATION: Inventory and API untouched ==="
echo "Inventory pods (should show original AGE, 0 RESTARTS):"
kubectl get pods -n app-legacy-inventory
echo ""
echo "API pods (should show original AGE, 0 RESTARTS):"
kubectl get pods -n app-modern-api

# Step 7: Show images are now different
echo ""
echo "=== Container images after patching ==="
echo "CRM:       $(kubectl get deployment legacy-crm-web -n app-legacy-crm -o jsonpath='{.spec.template.spec.containers[0].image}') <-- PATCHED"
echo "Inventory: $(kubectl get deployment legacy-inventory-web -n app-legacy-inventory -o jsonpath='{.spec.template.spec.containers[0].image}') <-- Original"
echo "API:       $(kubectl get deployment modern-api -n app-modern-api -o jsonpath='{.spec.template.spec.containers[0].image}')"

# =============================================================================
# DEMO: PATCH ROLLBACK (if something goes wrong)
# =============================================================================
#
# NARRATION: "What if the patch causes issues? In your current world, you'd 
# have to scramble to uninstall a Windows update. With containers, it's one 
# command."
#

# Rollback CRM to previous image
echo ""
echo "=== ROLLBACK: Reverting CRM to pre-patch state ==="
kubectl rollout undo deployment/legacy-crm-web -n app-legacy-crm
kubectl rollout status deployment/legacy-crm-web -n app-legacy-crm

# Verify rollback
echo ""
echo "=== After rollback ==="
echo "CRM image: $(kubectl get deployment legacy-crm-web -n app-legacy-crm -o jsonpath='{.spec.template.spec.containers[0].image}')"

# =============================================================================
# DEMO: INDEPENDENT SCALING
# =============================================================================

# Scale inventory for "peak warehouse season"
kubectl scale deployment/legacy-inventory-web --replicas=4 -n app-legacy-inventory

# CRM and API unaffected
kubectl get pods -A | grep -E "crm|inventory|api"

# Scale back down
kubectl scale deployment/legacy-inventory-web --replicas=2 -n app-legacy-inventory

# =============================================================================
# GET SERVICE ENDPOINTS
# =============================================================================

# Get LoadBalancer IPs
kubectl get svc -A | grep LoadBalancer

# Or formatted nicely
echo "CRM:       http://$(kubectl get svc legacy-crm-svc -n app-legacy-crm -o jsonpath='{.status.loadBalancer.ingress[0].ip}')"
echo "Inventory: http://$(kubectl get svc legacy-inventory-svc -n app-legacy-inventory -o jsonpath='{.status.loadBalancer.ingress[0].ip}')"
echo "API:       http://$(kubectl get svc modern-api-svc -n app-modern-api -o jsonpath='{.status.loadBalancer.ingress[0].ip}')"

# =============================================================================
# CLEANUP
# =============================================================================

# From repo root:
kubectl delete -f manifests/app-legacy-crm.yaml
kubectl delete -f manifests/app-legacy-inventory.yaml
kubectl delete -f manifests/app-modern-api.yaml

# Or delete all at once:
kubectl delete -f manifests/
