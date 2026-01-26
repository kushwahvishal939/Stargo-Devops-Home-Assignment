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

### Redis password is provided via environment variable:
```bash
PASSWORD=<redis_password>
```
## API Endpoint

### URL

```bash
/api/v1/music-albums?key=<INT>
```

### Example

```bash
/api/v1/music-albums?key=100
```


### Response

```bash
{"album":"Iron Maiden"}
```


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



## 🖥️ Environment

* OS: Ubuntu 22.04.3 LTS
* Kubernetes: Minikube (latest)
* Redis: 7.2+
* Ingress: Minikube NGINX Ingress addon

## Prerequisites (Additional Requirements)

The deploy.sh script automatically installs required tools if missing: ( Docker, kubectl, Minikube, OpenSSL )


## Deployment (Step-by-Step)

### Clone Repository

```bash
git clone <REPO_URL>
cd Stargo-Devops-Home-Assignment
```

### Run Deployment Script

```bash
chmod +x deploy.sh
./deploy.sh
```

## The script will:

* Install required tools (Docker, kubectl, Minikube, OpenSSL) if missing
* Fix Docker permission (docker group setup)
* Start Minikube
* Enable ingress addon
* Build Docker image inside Minikube
* Deploy Redis + App in Kubernetes
* Create self-signed TLS certificate and configure Ingress
* Add /etc/hosts entry automatically for music.local
* Run curl test to validate application access

## Access the Application (HTTPS)

After successful deployment, deploy.sh automatically adds the hostname entry in /etc/hosts.

### Test the API:

```bash
curl -k "https://music.local/api/v1/music-albums?key=100"
```

### Expected output:

```bash
{"album":"Iron Maiden"}
```

## Verify Kubernetes Resources

```bash
kubectl get pods -n music-env
kubectl get svc -n music-env
kubectl get ingress -n music-env
```

## Cleanup

```bash
kubectl delete ns music-env
minikube stop
```

## End of documentation
