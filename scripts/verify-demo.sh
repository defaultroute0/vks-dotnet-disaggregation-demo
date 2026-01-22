#!/bin/bash
# verify-demo.sh
# Verification script to validate deployment and show differences between apps
# Run this after deploying to verify everything is working

set -e

BOLD='\033[1m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo ""
echo -e "${BOLD}=============================================="
echo "VKS .NET Disaggregation Demo - Verification"
echo -e "==============================================${NC}"
echo ""

# ------------------------------------------------------------------------------
# SECTION 1: Cluster Health
# ------------------------------------------------------------------------------
echo -e "${BLUE}${BOLD}[1] CLUSTER HEALTH${NC}"
echo "-------------------------------------------"
echo ""

echo -e "${YELLOW}Node Status:${NC}"
kubectl get nodes -o wide
echo ""

echo -e "${YELLOW}Windows Nodes:${NC}"
kubectl get nodes -l kubernetes.io/os=windows -o custom-columns=NAME:.metadata.name,STATUS:.status.conditions[-1].type,VERSION:.status.nodeInfo.kubeletVersion
echo ""

echo -e "${YELLOW}Linux Nodes:${NC}"
kubectl get nodes -l kubernetes.io/os=linux -o custom-columns=NAME:.metadata.name,STATUS:.status.conditions[-1].type,VERSION:.status.nodeInfo.kubeletVersion
echo ""

# ------------------------------------------------------------------------------
# SECTION 2: Namespace Verification
# ------------------------------------------------------------------------------
echo -e "${BLUE}${BOLD}[2] NAMESPACES - Each App Isolated${NC}"
echo "-------------------------------------------"
echo ""

echo -e "${YELLOW}Demo Namespaces:${NC}"
kubectl get namespaces -l environment=demo -o custom-columns=NAMESPACE:.metadata.name,TEAM:.metadata.labels.app-team,TYPE:.metadata.labels.workload-type
echo ""

# ------------------------------------------------------------------------------
# SECTION 3: Pod Status
# ------------------------------------------------------------------------------
echo -e "${BLUE}${BOLD}[3] POD STATUS${NC}"
echo "-------------------------------------------"
echo ""

echo -e "${YELLOW}All Demo Pods:${NC}"
kubectl get pods -A -l environment=demo -o wide 2>/dev/null || \
kubectl get pods -n app-legacy-crm -o wide && \
kubectl get pods -n app-legacy-inventory -o wide && \
kubectl get pods -n app-modern-api -o wide
echo ""

# ------------------------------------------------------------------------------
# SECTION 4: Version Differences (KEY DEMO POINT)
# ------------------------------------------------------------------------------
echo -e "${BLUE}${BOLD}[4] APPLICATION VERSIONS - Different Versions, Different Lifecycles${NC}"
echo "-------------------------------------------"
echo ""

echo -e "${YELLOW}Version Labels per App:${NC}"
echo ""
echo "┌─────────────────────────┬──────────┬─────────────────────────┬──────────┐"
echo "│ Application             │ Version  │ Framework               │ OS       │"
echo "├─────────────────────────┼──────────┼─────────────────────────┼──────────┤"

# CRM
CRM_VER=$(kubectl get deployment legacy-crm-web -n app-legacy-crm -o jsonpath='{.metadata.labels.version}' 2>/dev/null || echo "N/A")
CRM_FW=$(kubectl get deployment legacy-crm-web -n app-legacy-crm -o jsonpath='{.metadata.labels.framework}' 2>/dev/null || echo "N/A")
printf "│ %-23s │ %-8s │ %-23s │ %-8s │\n" "Legacy CRM" "$CRM_VER" "$CRM_FW" "Windows"

# Inventory  
INV_VER=$(kubectl get deployment legacy-inventory-web -n app-legacy-inventory -o jsonpath='{.metadata.labels.version}' 2>/dev/null || echo "N/A")
INV_FW=$(kubectl get deployment legacy-inventory-web -n app-legacy-inventory -o jsonpath='{.metadata.labels.framework}' 2>/dev/null || echo "N/A")
printf "│ %-23s │ %-8s │ %-23s │ %-8s │\n" "Legacy Inventory" "$INV_VER" "$INV_FW" "Windows"

# Modern API
API_VER=$(kubectl get deployment modern-api -n app-modern-api -o jsonpath='{.metadata.labels.version}' 2>/dev/null || echo "N/A")
API_FW=$(kubectl get deployment modern-api -n app-modern-api -o jsonpath='{.metadata.labels.framework}' 2>/dev/null || echo "N/A")
printf "│ %-23s │ %-8s │ %-23s │ %-8s │\n" "Modern API" "$API_VER" "$API_FW" "Linux"

echo "└─────────────────────────┴──────────┴─────────────────────────┴──────────┘"
echo ""

echo -e "${GREEN}KEY POINT: Each app has its own version and can be updated independently.${NC}"
echo -e "${GREEN}No more 'upgrade IIS and hope nothing breaks' scenarios.${NC}"
echo ""

# ------------------------------------------------------------------------------
# SECTION 5: ConfigMaps - Application Metadata
# ------------------------------------------------------------------------------
echo -e "${BLUE}${BOLD}[5] APPLICATION METADATA (from ConfigMaps)${NC}"
echo "-------------------------------------------"
echo ""

echo -e "${YELLOW}CRM Configuration:${NC}"
kubectl get configmap crm-config -n app-legacy-crm -o jsonpath='{.data}' 2>/dev/null | tr ',' '\n' | tr -d '{}' | sed 's/:/: /g' || echo "ConfigMap not found"
echo ""
echo ""

echo -e "${YELLOW}Inventory Configuration:${NC}"
kubectl get configmap inventory-config -n app-legacy-inventory -o jsonpath='{.data}' 2>/dev/null | tr ',' '\n' | tr -d '{}' | sed 's/:/: /g' || echo "ConfigMap not found"
echo ""
echo ""

echo -e "${YELLOW}Modern API Configuration:${NC}"
kubectl get configmap api-config -n app-modern-api -o jsonpath='{.data}' 2>/dev/null | tr ',' '\n' | tr -d '{}' | sed 's/:/: /g' || echo "ConfigMap not found"
echo ""
echo ""

# ------------------------------------------------------------------------------
# SECTION 6: Container Images
# ------------------------------------------------------------------------------
echo -e "${BLUE}${BOLD}[6] CONTAINER IMAGES - Independent Patch Levels${NC}"
echo "-------------------------------------------"
echo ""

echo -e "${YELLOW}Current images per app:${NC}"
echo ""
CRM_IMG=$(kubectl get deployment legacy-crm-web -n app-legacy-crm -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null || echo "Not deployed")
INV_IMG=$(kubectl get deployment legacy-inventory-web -n app-legacy-inventory -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null || echo "Not deployed")
API_IMG=$(kubectl get deployment modern-api -n app-modern-api -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null || echo "Not deployed")

echo "  CRM:       $CRM_IMG"
echo "  Inventory: $INV_IMG"
echo "  API:       $API_IMG"
echo ""
echo -e "${GREEN}KEY POINT: Each app can run different base images / patch levels.${NC}"
echo -e "${GREEN}Patch CRM today, patch Inventory next month - your choice.${NC}"
echo ""

# ------------------------------------------------------------------------------
# SECTION 7: Resource Allocation
# ------------------------------------------------------------------------------
echo -e "${BLUE}${BOLD}[7] RESOURCE ALLOCATION - Isolation via Quotas${NC}"
echo "-------------------------------------------"
echo ""

echo -e "${YELLOW}Resource Quotas per Namespace:${NC}"
echo ""
echo "CRM Quota:"
kubectl get resourcequota crm-quota -n app-legacy-crm -o custom-columns=CPU-REQ:.spec.hard.requests\\.cpu,MEM-REQ:.spec.hard.requests\\.memory,CPU-LIM:.spec.hard.limits\\.cpu,MEM-LIM:.spec.hard.limits\\.memory 2>/dev/null || echo "  Not found"
echo ""
echo "Inventory Quota:"
kubectl get resourcequota inventory-quota -n app-legacy-inventory -o custom-columns=CPU-REQ:.spec.hard.requests\\.cpu,MEM-REQ:.spec.hard.requests\\.memory,CPU-LIM:.spec.hard.limits\\.cpu,MEM-LIM:.spec.hard.limits\\.memory 2>/dev/null || echo "  Not found"
echo ""
echo "API Quota:"
kubectl get resourcequota api-quota -n app-modern-api -o custom-columns=CPU-REQ:.spec.hard.requests\\.cpu,MEM-REQ:.spec.hard.requests\\.memory,CPU-LIM:.spec.hard.limits\\.cpu,MEM-LIM:.spec.hard.limits\\.memory 2>/dev/null || echo "  Not found"
echo ""

# ------------------------------------------------------------------------------
# SECTION 8: Service Endpoints
# ------------------------------------------------------------------------------
echo -e "${BLUE}${BOLD}[8] SERVICE ENDPOINTS - Access Points${NC}"
echo "-------------------------------------------"
echo ""

echo -e "${YELLOW}LoadBalancer Services:${NC}"
kubectl get svc -A -l environment=demo 2>/dev/null || \
(kubectl get svc -n app-legacy-crm && kubectl get svc -n app-legacy-inventory && kubectl get svc -n app-modern-api)
echo ""

echo -e "${YELLOW}Access URLs (once EXTERNAL-IP is assigned):${NC}"
CRM_IP=$(kubectl get svc legacy-crm-svc -n app-legacy-crm -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "<pending>")
INV_IP=$(kubectl get svc legacy-inventory-svc -n app-legacy-inventory -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "<pending>")
API_IP=$(kubectl get svc modern-api-svc -n app-modern-api -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "<pending>")
echo "  CRM:       http://${CRM_IP}"
echo "  Inventory: http://${INV_IP}"
echo "  API:       http://${API_IP}"
echo ""

# ------------------------------------------------------------------------------
# SECTION 9: Proof of Node Placement
# ------------------------------------------------------------------------------
echo -e "${BLUE}${BOLD}[9] NODE PLACEMENT - Windows vs Linux${NC}"
echo "-------------------------------------------"
echo ""

echo -e "${YELLOW}Pod to Node Mapping:${NC}"
echo ""
echo "Windows Workloads (CRM + Inventory):"
kubectl get pods -n app-legacy-crm -o custom-columns=POD:.metadata.name,NODE:.spec.nodeName,STATUS:.status.phase 2>/dev/null || echo "  Not deployed"
kubectl get pods -n app-legacy-inventory -o custom-columns=POD:.metadata.name,NODE:.spec.nodeName,STATUS:.status.phase 2>/dev/null || echo "  Not deployed"
echo ""
echo "Linux Workloads (Modern API):"
kubectl get pods -n app-modern-api -o custom-columns=POD:.metadata.name,NODE:.spec.nodeName,STATUS:.status.phase 2>/dev/null || echo "  Not deployed"
echo ""

# ------------------------------------------------------------------------------
# Summary
# ------------------------------------------------------------------------------
echo -e "${BLUE}${BOLD}=============================================="
echo "VERIFICATION SUMMARY"
echo -e "==============================================${NC}"
echo ""

# Count running pods
CRM_READY=$(kubectl get deployment legacy-crm-web -n app-legacy-crm -o jsonpath='{.status.readyReplicas}' 2>/dev/null || echo "0")
INV_READY=$(kubectl get deployment legacy-inventory-web -n app-legacy-inventory -o jsonpath='{.status.readyReplicas}' 2>/dev/null || echo "0")
API_READY=$(kubectl get deployment modern-api -n app-modern-api -o jsonpath='{.status.readyReplicas}' 2>/dev/null || echo "0")

echo "Application Status:"
echo "  ✓ Legacy CRM:       ${CRM_READY:-0}/2 replicas ready"
echo "  ✓ Legacy Inventory: ${INV_READY:-0}/2 replicas ready"
echo "  ✓ Modern API:       ${API_READY:-0}/2 replicas ready"
echo ""

if [[ "$CRM_READY" == "2" && "$INV_READY" == "2" && "$API_READY" == "2" ]]; then
    echo -e "${GREEN}${BOLD}All applications deployed successfully!${NC}"
else
    echo -e "${YELLOW}Some pods still starting. Windows containers take 2-5 minutes on first pull.${NC}"
    echo "Run 'kubectl get pods -A -w' to watch progress."
fi
echo ""
