#!/bin/bash
set -e

NAMESPACE="music-env"
APP_IMAGE="music-env:latest"
HOSTNAME="music.local"

PROJECT_DIR="$(pwd)"
RUN_AS_USER="ubuntu"
UBUNTU_KUBECONFIG="/home/ubuntu/.kube/config"

echo "=============================="
echo "✅ FULL DEPLOY SCRIPT (Working + Hosts Auto Setup)"
echo "=============================="

# ------------------------------------------------------
# If script is run as ROOT:
# - point kubectl to ubuntu kubeconfig (so root kubectl works)
# - fix ownership
# - re-run as ubuntu for minikube docker driver safety
# ------------------------------------------------------
if [ "$(id -u)" -eq 0 ]; then
  echo "❌ You are running this script as ROOT."

  if [ -f "$UBUNTU_KUBECONFIG" ]; then
    echo "✅ Setting KUBECONFIG for root to use Minikube cluster..."
    export KUBECONFIG="$UBUNTU_KUBECONFIG"
    echo "export KUBECONFIG=$UBUNTU_KUBECONFIG" >> /root/.bashrc || true
  fi

  echo "✅ Fixing ownership of project folder..."
  chown -R $RUN_AS_USER:$RUN_AS_USER "$PROJECT_DIR" || true

  echo "✅ Re-running as user: $RUN_AS_USER"
  exec sudo -u "$RUN_AS_USER" -H bash -c "cd '$PROJECT_DIR' && bash deploy.sh"
fi

# -------------------------------
# Dependency check
# -------------------------------
echo "✅ Checking dependencies..."
for cmd in kubectl minikube openssl docker; do
  if ! command -v $cmd >/dev/null 2>&1; then
    echo "❌ Missing dependency: $cmd"
    exit 1
  fi
done

# -------------------------------
# Docker permission check
# -------------------------------
echo "✅ Checking Docker permission..."
if ! docker ps >/dev/null 2>&1; then
  echo "❌ Docker permission issue detected."
  echo "✅ Fixing docker access for current user..."
  sudo usermod -aG docker $USER || true
  echo "⚠️ Run: newgrp docker OR logout-login then rerun script"
fi

# -------------------------------
# Start Minikube
# -------------------------------
echo "✅ Starting minikube..."
minikube start --driver=docker

# -------------------------------
# Ensure kubectl context is minikube
# -------------------------------
echo "✅ Setting kubectl context to minikube..."
kubectl config use-context minikube >/dev/null 2>&1 || true

echo "✅ Cluster nodes:"
kubectl get nodes

# -------------------------------
# Enable ingress
# -------------------------------
echo "✅ Enabling ingress..."
minikube addons enable ingress

# -------------------------------
# Create namespace
# -------------------------------
echo "✅ Creating namespace..."
kubectl apply -f k8s/namespace.yaml

# -------------------------------
# Create Redis secret
# -------------------------------
echo "✅ Creating Redis secret..."
kubectl apply -f k8s/redis-secret.yaml

# -------------------------------
# Create Redis RDB configmap from data.rdb
# -------------------------------
echo "✅ Creating Redis RDB configmap from data.rdb..."
kubectl -n $NAMESPACE delete configmap redis-rdb --ignore-not-found
kubectl -n $NAMESPACE create configmap redis-rdb --from-file=data.rdb=./data.rdb

# -------------------------------
# Build docker image in minikube docker
# -------------------------------
echo "✅ Building app docker image inside minikube docker..."
eval $(minikube docker-env)
docker build -t $APP_IMAGE .

# -------------------------------
# Apply Redis manifests
# -------------------------------
echo "✅ Applying Redis manifests..."
kubectl apply -f k8s/redis-service.yaml
kubectl apply -f k8s/redis-statefulset.yaml

echo "✅ Waiting for Redis to be ready..."
kubectl -n $NAMESPACE rollout status statefulset redis --timeout=180s

# -------------------------------
# Apply App manifests
# -------------------------------
echo "✅ Applying App manifests..."
kubectl apply -f k8s/app-service.yaml
kubectl apply -f k8s/app-deployment.yaml

echo "✅ Waiting for App to be ready..."
kubectl -n $NAMESPACE rollout status deploy music-env --timeout=180s

# -------------------------------
# Create TLS cert
# -------------------------------
echo "✅ Creating self-signed TLS certificate..."
rm -rf certs
mkdir -p certs
chmod 755 certs

openssl req -x509 -nodes -newkey rsa:2048 \
  -keyout certs/tls.key \
  -out certs/tls.crt \
  -days 365 \
  -subj "/CN=$HOSTNAME/O=music-env"

kubectl -n $NAMESPACE delete secret music-tls --ignore-not-found
kubectl -n $NAMESPACE create secret tls music-tls \
  --cert=certs/tls.crt \
  --key=certs/tls.key

# -------------------------------
# Apply ingress + network policy
# -------------------------------
echo "✅ Applying ingress..."
kubectl apply -f k8s/ingress.yaml

echo "✅ Applying network policies..."
kubectl apply -f k8s/networkpolicy.yaml

# -------------------------------
# Add /etc/hosts entry for music.local
# -------------------------------
MINIKUBE_IP="$(minikube ip)"

echo "✅ Minikube IP: $MINIKUBE_IP"
echo "✅ Adding entry into /etc/hosts for $HOSTNAME ..."

if getent hosts "$HOSTNAME" >/dev/null 2>&1; then
  echo "✅ $HOSTNAME already exists in /etc/hosts"
else
  echo "$MINIKUBE_IP $HOSTNAME" | sudo tee -a /etc/hosts >/dev/null
  echo "✅ Added: $MINIKUBE_IP $HOSTNAME"
fi

echo "✅ Verifying DNS resolution..."
getent hosts "$HOSTNAME" || true

echo "✅ Pinging hostname..."
ping -c 2 "$HOSTNAME" || true

# -------------------------------
# Final test
# -------------------------------
echo ""
echo "✅ Deployment complete!"
echo ""
echo "➡️ Test command:"
echo "curl -k https://$HOSTNAME/api/v1/music-albums?key=100"
echo ""

echo "✅ Running curl test now..."
curl -k "https://$HOSTNAME/api/v1/music-albums?key=100" || true
echo ""
