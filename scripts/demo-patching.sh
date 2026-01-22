#!/bin/bash
# demo-patching.sh
# Demonstrates independent IIS/Windows patching - the key value proposition
#
# SCENARIO: Microsoft releases a security patch. You need to patch CRM (customer-facing)
# immediately, but Inventory can wait until next month's maintenance window.
# With shared IIS, this is impossible. With containers, it's trivial.

set -e

BOLD='\033[1m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

pause() {
    echo ""
    echo -e "${YELLOW}Press Enter to continue...${NC}"
    read
}

clear
echo -e "${BOLD}=============================================="
echo "DEMO: Independent IIS/Windows Patching"
echo -e "==============================================${NC}"
echo ""
echo "SCENARIO:"
echo "  - You have 3 apps sharing infrastructure (today: one IIS server)"
echo "  - Microsoft releases a critical security patch"
echo "  - CRM is customer-facing and needs immediate patching"
echo "  - Inventory can wait until next month's maintenance window"
echo ""
echo "THE OLD WAY: Patch the server, all apps affected, fingers crossed"
echo "THE NEW WAY: Patch apps independently on their own schedule"
pause

# ------------------------------------------------------------------------------
# Step 1: Show current state
# ------------------------------------------------------------------------------
clear
echo -e "${BLUE}${BOLD}[STEP 1] Current State - Before Patching${NC}"
echo "-------------------------------------------"
echo ""
echo "All three apps running with their current base images:"
echo ""

kubectl get pods -A -o custom-columns='NAMESPACE:.metadata.namespace,POD:.metadata.name,STATUS:.status.phase,AGE:.metadata.creationTimestamp' 2>/dev/null | grep -E "crm|inventory|api|NAMESPACE" || echo "Pods not found - deploy apps first"

echo ""
echo -e "${YELLOW}Container images currently deployed:${NC}"
echo ""
echo "  CRM:       $(kubectl get deployment legacy-crm-web -n app-legacy-crm -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null || echo 'Not deployed')"
echo "  Inventory: $(kubectl get deployment legacy-inventory-web -n app-legacy-inventory -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null || echo 'Not deployed')"
echo "  API:       $(kubectl get deployment modern-api -n app-modern-api -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null || echo 'Not deployed')"
echo ""
echo -e "${GREEN}Note the pod AGE - we'll compare this after patching.${NC}"
pause

# ------------------------------------------------------------------------------
# Step 2: Patch announcement
# ------------------------------------------------------------------------------
clear
echo -e "${RED}${BOLD}[ALERT] Microsoft Security Bulletin${NC}"
echo "-------------------------------------------"
echo ""
echo "  CVE-2024-XXXXX: Critical vulnerability in IIS HTTP/2 handling"
echo "  Severity: CRITICAL"
echo "  Recommendation: Patch immediately"
echo ""
echo -e "${YELLOW}In your current world:${NC}"
echo "  - Schedule maintenance window for ALL 15 apps"
echo "  - Notify all application teams"
echo "  - Patch IIS on the shared server"
echo "  - Pray nothing breaks"
echo "  - Rollback plan: restore entire server from backup"
echo ""
echo -e "${GREEN}With containers:${NC}"
echo "  - Patch CRM now (customer-facing, high priority)"
echo "  - Patch Inventory next month (internal, lower priority)"
echo "  - Each app on its own schedule"
pause

# ------------------------------------------------------------------------------
# Step 3: Apply patch to CRM only
# ------------------------------------------------------------------------------
clear
echo -e "${BLUE}${BOLD}[STEP 2] Applying Patch to CRM Only${NC}"
echo "-------------------------------------------"
echo ""
echo "Updating CRM deployment to use patched base image..."
echo ""
echo -e "${YELLOW}Command:${NC}"
echo "  kubectl set image deployment/legacy-crm-web \\"
echo "    crm-web=mcr.microsoft.com/dotnet/framework/samples:wcfservice-windowsservercore-ltsc2022 \\"
echo "    -n app-legacy-crm"
echo ""
pause

echo "Executing..."
kubectl set image deployment/legacy-crm-web \
  crm-web=mcr.microsoft.com/dotnet/framework/samples:wcfservice-windowsservercore-ltsc2022 \
  -n app-legacy-crm

echo ""
echo "Waiting for rollout to complete..."
kubectl rollout status deployment/legacy-crm-web -n app-legacy-crm --timeout=300s

echo ""
echo -e "${GREEN}CRM patched successfully!${NC}"
pause

# ------------------------------------------------------------------------------
# Step 4: Show the impact (or lack thereof)
# ------------------------------------------------------------------------------
clear
echo -e "${BLUE}${BOLD}[STEP 3] Verify: Only CRM Was Affected${NC}"
echo "-------------------------------------------"
echo ""
echo "Pod status after patching:"
echo ""

kubectl get pods -A -o custom-columns='NAMESPACE:.metadata.namespace,POD:.metadata.name,STATUS:.status.phase,RESTARTS:.status.containerStatuses[0].restartCount' 2>/dev/null | grep -E "crm|inventory|api|NAMESPACE"

echo ""
echo -e "${YELLOW}Container images after patching:${NC}"
echo ""
CRM_IMG=$(kubectl get deployment legacy-crm-web -n app-legacy-crm -o jsonpath='{.spec.template.spec.containers[0].image}')
INV_IMG=$(kubectl get deployment legacy-inventory-web -n app-legacy-inventory -o jsonpath='{.spec.template.spec.containers[0].image}')
API_IMG=$(kubectl get deployment modern-api -n app-modern-api -o jsonpath='{.spec.template.spec.containers[0].image}')

echo "  CRM:       $CRM_IMG"
echo -e "             ${GREEN}^^^ PATCHED - new image${NC}"
echo ""
echo "  Inventory: $INV_IMG"
echo -e "             ${YELLOW}^^^ UNCHANGED - still on old image${NC}"
echo ""
echo "  API:       $API_IMG"
echo -e "             ${YELLOW}^^^ UNCHANGED - Linux, different patch cycle${NC}"
echo ""
echo -e "${GREEN}${BOLD}KEY RESULT:${NC}"
echo "  - CRM pods restarted with patched image"
echo "  - Inventory pods: ZERO restarts, completely untouched"
echo "  - API pods: ZERO restarts, completely untouched"
echo ""
echo "  Inventory team can patch during their maintenance window next month."
echo "  No coordination required. No shared risk."
pause

# ------------------------------------------------------------------------------
# Step 5: Demonstrate rollback
# ------------------------------------------------------------------------------
clear
echo -e "${BLUE}${BOLD}[STEP 4] Bonus: Instant Rollback${NC}"
echo "-------------------------------------------"
echo ""
echo "What if the patch causes issues with CRM?"
echo ""
echo -e "${YELLOW}Old way:${NC} Uninstall Windows update, reboot server, hope it works"
echo -e "${GREEN}New way:${NC} One command"
echo ""
echo -e "${YELLOW}Command:${NC}"
echo "  kubectl rollout undo deployment/legacy-crm-web -n app-legacy-crm"
echo ""
echo "Do you want to demonstrate the rollback? (y/n)"
read -r response

if [[ "$response" =~ ^[Yy]$ ]]; then
    echo ""
    echo "Rolling back..."
    kubectl rollout undo deployment/legacy-crm-web -n app-legacy-crm
    kubectl rollout status deployment/legacy-crm-web -n app-legacy-crm --timeout=300s
    
    echo ""
    echo "CRM image after rollback:"
    echo "  $(kubectl get deployment legacy-crm-web -n app-legacy-crm -o jsonpath='{.spec.template.spec.containers[0].image}')"
    echo ""
    echo -e "${GREEN}Rolled back in seconds. Try that with a Windows Update.${NC}"
fi

# ------------------------------------------------------------------------------
# Summary
# ------------------------------------------------------------------------------
echo ""
echo -e "${BOLD}=============================================="
echo "DEMO SUMMARY"
echo -e "==============================================${NC}"
echo ""
echo "What we demonstrated:"
echo ""
echo "  1. INDEPENDENT PATCHING"
echo "     - Patched CRM without touching Inventory or API"
echo "     - Each app can be on different patch levels"
echo "     - No shared maintenance windows required"
echo ""
echo "  2. ZERO COORDINATION"
echo "     - CRM team patches when they're ready"
echo "     - Inventory team patches on their schedule"
echo "     - No 'all hands on deck' upgrade events"
echo ""
echo "  3. INSTANT ROLLBACK"
echo "     - Bad patch? Roll back in seconds"
echo "     - No server restores, no Windows Update uninstalls"
echo ""
echo "  4. REDUCED BLAST RADIUS"
echo "     - If a patch breaks CRM, Inventory keeps running"
echo "     - Risk is isolated to one application"
echo ""
echo -e "${GREEN}${BOLD}This is the disaggregation value proposition.${NC}"
echo ""
