
# Stargo DevOps Home Assignment — Music App + Redis on Kubernetes (Minikube)

## Purpose

Deploy a Go-based web server application with a single Redis database in Kubernetes.
The server exposes an API on port **9090** and fetches album data from Redis.

---

## Application Details

### Server

* Language: Go (latest)
* Runs as:

  ```bash
  ./server <redis_host>:<redis_port>
  ```
* Redis password is provided via environment variable:

  ```bash
  PASSWORD=<redis_password>
  ```

### API Endpoint

* URL:

  ```bash
  /api/v1/music-albums?key=<INT>
  ```
* Example:

  ```bash
  /api/v1/music-albums?key=100
  ```
* Response:

  ```json
  {"album":"Iron Maiden"}
  ```

---

## Requirements Implemented

* Single Redis instance (replicas = 1)
* Redis password protection enabled (default user)
* Multiple web server replicas (replicas = 3)
* Namespace isolation (`music-env`)
* CPU/Memory requests & limits for server pods
* TLS enabled via NGINX Ingress (self-signed certificate)
* Internal traffic (server → redis) remains unencrypted (allowed)
* Infrastructure deployed using Kubernetes manifests + shell script
* Works on Ubuntu 22.04.3 LTS (clean machine)

---

## 🖥️ Environment

* OS: Ubuntu 22.04.3 LTS
* Kubernetes: Minikube (latest)
* Redis: 7.2+
* Ingress: Minikube NGINX Ingress addon

---
---

## Prerequisites (Additional Requirements)

Minikube should be installed. Install the following tools on Ubuntu 22.04.3 LTS:

### 1) Docker + base utilities

```bash
sudo apt update
sudo apt install -y docker.io openssl tar
sudo usermod -aG docker $USER
newgrp docker
```

### 2) kubectl

```bash
sudo snap install kubectl --classic
```

### 3) Go (latest)

```bash
sudo snap install go --classic
```

### Verify installation

```bash
docker --version
kubectl version --client
go version
minikube version
```

##  Deployment (Step-by-Step)

### 1) Clone Repository

```bash
git clone <REPO_URL>
cd Stargo-Devops-Home-Assignment
```

### 2) Run Deployment Script

```bash
chmod +x deploy.sh
./deploy.sh
```

The script will:

* Start Minikube
* Enable ingress addon
* Build Go binary (Linux x86_64)
* Build Docker image inside Minikube
* Deploy Redis + App in Kubernetes
* Create self-signed TLS certificate and configure Ingress

---

## Access the Application (HTTPS)

### 1) Get Minikube IP

```bash
minikube ip
```

### 2) Add local DNS mapping

Edit hosts file:

```bash
sudo nano /etc/hosts
```

Add line:

```txt
<MINIKUBE_IP> music.local
```

---

## Test the API

```bash
curl -k "https://music.local/api/v1/music-albums?key=100"
<img width="616" height="181" alt="Screen Shot 2026-01-25 at 2 39 15 PM" src="https://github.com/user-attachments/assets/65153653-59fc-4faa-a737-9531c11887e1" />


```

Expected output:

```json
{"album":"Iron Maiden"}
```

---

## Verify Kubernetes Resources

```bash
kubectl get pods -n music-env
kubectl get svc -n music-env
kubectl get ingress -n music-env
```

---

## Cleanup

```bash
kubectl delete ns music-env
minikube stop
```

---

End of documentation
