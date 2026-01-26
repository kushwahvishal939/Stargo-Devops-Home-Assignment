#!/bin/bash
set -e

NAMESPACE="music-env"
APP_IMAGE="music-env:latest"
HOSTNAME="music.local"
RUN_AS_USER="ubuntu"

echo "=============================="
echo "✅ FULL DEPLOY SCRIPT (End-to-End Working)"
echo "=============================="

# -------------------------------
# 0) If ROOT -> re-run as ubuntu
# -------------------------------
if [ "$(id -u)" -eq 0 ]; then
  echo "❌ Running as ROOT. Switching to $RUN_AS_USER..."

  if id "$RUN_AS_USER" >/dev/null 2>&1; then
    chown -R $RUN_AS_USER:$RUN_AS_USER "$(pwd)" || true
    exec sudo -u "$RUN_AS_USER" -H bash -c "cd '$(pwd)' && bash deploy.sh"
  else
    echo "❌ User '$RUN_AS_USER' not found."
    exit 1
  fi
fi

# -------------------------------
# 1) Install base packages
# -------------------------------
echo "✅ Installing base dependencies..."
sudo apt update -y
sudo apt install -y curl wget apt-transport-https ca-certificates gnupg lsb-release conntrack openssl

# -------------------------------
# 2) Install Docker
# -------------------------------
if ! command -v docker >/dev/null 2>&1; then
  echo "✅ Installing Docker..."
  sudo apt install -y docker.io
  sudo systemctl enable docker
  sudo systemctl start docker
else
  echo "✅ Docker already installed."
fi

# -------------------------------
# 3) Docker permission fix
# -------------------------------
echo "✅ Fixing Docker permission for current user..."
sudo usermod -aG docker $USER || true

echo "✅ Reloading docker group in current session..."
# this will open a subshell with docker group active
newgrp docker <<EOF

echo "✅ Docker access test..."
docker ps >/dev/null 2>&1 || (echo "❌ Docker still not accessible. Logout/Login then run again." && exit 1)

# -------------------------------
# 4) Install kubectl
# -------------------------------
if ! command -v kubectl >/dev/null 2>&1; then
  echo "✅ Installing kubectl..."
  curl -LO "https://dl.k8s.io/release/\$(curl -Ls https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
  sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
  rm -f kubectl
else
  echo "✅ kubectl already installed."
fi

# -------------------------------
# 5) Install Minikube
# -------------------------------
if ! command -v minikube >/dev/null 2>&1; then
  echo "✅ Installing Minikube..."
  curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
  sudo install minikube-linux-amd64 /usr/local/bin/minikube
  rm -f minikube-linux-amd64
else
  echo "✅ Minikube already installed."
fi

echo "✅ Versions:"
docker --version || true
kubectl version --client || true
minikube version || true

# -------------------------------
# 6) Start Minikube
# -------------------------------
echo "✅ Starting Minikube..."
minikube start --driver=docker

kubectl config use-context minikube >/dev/null 2>&1 || true
kubectl get nodes

# -------------------------------
# 7) Enable ingress
# -------------------------------
echo "✅ Enabling ingress..."
minikube addons enable ingress

# Wait ingress controller
echo "✅ Waiting for ingress controller..."
kubectl -n ingress-nginx rollout status deploy/ingress-nginx-controller --timeout=240s || true

# -------------------------------
# 8) Deploy namespace + redis + app
# -------------------------------
echo "✅ Creating namespace..."
kubectl apply -f k8s/namespace.yaml

echo "✅ Creating Redis secret..."
kubectl apply -f k8s/redis-secret.yaml

echo "✅ Creating Redis RDB configmap..."
kubectl -n $NAMESPACE delete configmap redis-rdb --ignore-not-found
kubectl -n $NAMESPACE create configmap redis-rdb --from-file=data.rdb=./data.rdb

echo "✅ Building app image inside Minikube..."
eval \$(minikube docker-env)
docker build -t $APP_IMAGE .

echo "✅ Applying Redis manifests..."
kubectl apply -f k8s/redis-service.yaml
kubectl apply -f k8s/redis-statefulset.yaml
kubectl -n $NAMESPACE rollout status statefulset redis --timeout=180s

echo "✅ Applying App manifests..."
kubectl apply -f k8s/app-service.yaml
kubectl apply -f k8s/app-deployment.yaml
kubectl -n $NAMESPACE rollout status deploy music-env --timeout=180s

# -------------------------------
# 9) TLS Cert + Secret
# -------------------------------
echo "✅ Creating TLS certificate..."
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
# 10) Ingress + NetworkPolicy
# -------------------------------
echo "✅ Applying ingress..."
kubectl apply -f k8s/ingress.yaml

echo "✅ Applying networkpolicy..."
kubectl apply -f k8s/networkpolicy.yaml

# -------------------------------
# 11) Add /etc/hosts entry
# -------------------------------
MINIKUBE_IP=\$(minikube ip)
echo "✅ Minikube IP: \$MINIKUBE_IP"

if ! getent hosts $HOSTNAME >/dev/null 2>&1; then
  echo "✅ Adding /etc/hosts entry..."
  echo "\$MINIKUBE_IP $HOSTNAME" | sudo tee -a /etc/hosts >/dev/null
fi

echo "✅ DNS check:"
getent hosts $HOSTNAME || true

# -------------------------------
# 12) Final Test
# -------------------------------
echo ""
echo "✅ DEPLOYMENT DONE ✅"
echo "➡️ Test:"
echo "curl -k https://$HOSTNAME/api/v1/music-albums?key=100"
echo ""

curl -k "https://$HOSTNAME/api/v1/music-albums?key=100" || true

EOF
