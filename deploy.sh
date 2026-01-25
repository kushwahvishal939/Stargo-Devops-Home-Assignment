#!/bin/bash
set -e

NAMESPACE="music-env"
APP_IMAGE="music-env:latest"
HOSTNAME="music.local"

echo "✅ Checking dependencies..."
for cmd in kubectl minikube openssl; do
  if ! command -v $cmd >/dev/null 2>&1; then
    echo "❌ Missing: $cmd"
    exit 1
  fi
done

echo "✅ Starting minikube..."
minikube start --driver=docker

echo "✅ Enabling ingress..."
minikube addons enable ingress

echo "✅ Creating namespace..."
kubectl apply -f k8s/namespace.yaml

echo "✅ Creating Redis secret..."
kubectl apply -f k8s/redis-secret.yaml

echo "✅ Creating Redis RDB configmap from data.rdb..."
kubectl -n $NAMESPACE delete configmap redis-rdb --ignore-not-found
kubectl -n $NAMESPACE create configmap redis-rdb --from-file=data.rdb=./data.rdb

echo "✅ Building app docker image inside minikube docker..."
eval $(minikube docker-env)
docker build -t $APP_IMAGE .

echo "✅ Applying Redis manifests..."
kubectl apply -f k8s/redis-service.yaml
kubectl apply -f k8s/redis-statefulset.yaml

echo "✅ Waiting for Redis to be ready..."
kubectl -n $NAMESPACE rollout status statefulset redis --timeout=180s

echo "✅ Applying App manifests..."
kubectl apply -f k8s/app-service.yaml
kubectl apply -f k8s/app-deployment.yaml

echo "✅ Waiting for App to be ready..."
kubectl -n $NAMESPACE rollout status deploy music-env --timeout=180s

echo "✅ Creating self-signed TLS certificate..."
mkdir -p certs

openssl req -x509 -nodes -newkey rsa:2048 \
  -keyout certs/tls.key \
  -out certs/tls.crt \
  -days 365 \
  -subj "/CN=$HOSTNAME/O=music-env"

kubectl -n $NAMESPACE delete secret music-tls --ignore-not-found
kubectl -n $NAMESPACE create secret tls music-tls \
  --cert=certs/tls.crt \
  --key=certs/tls.key

echo "✅ Applying ingress..."
kubectl apply -f k8s/ingress.yaml

echo "✅ Applying network policies..."
kubectl apply -f k8s/networkpolicy.yaml

echo ""
echo "✅ Deployment complete!"
echo ""
echo "➡️ Add this entry to your /etc/hosts:"
echo "$(minikube ip)   $HOSTNAME"
echo ""
echo "➡️ Test command:"
echo "curl -k https://$HOSTNAME/api/v1/music-albums?key=100"
echo ""