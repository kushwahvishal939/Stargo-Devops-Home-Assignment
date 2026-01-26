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
