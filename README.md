# Plateforme E-Commerce Cloud-Native — Migration Microservices, Docker Compose & Kubernetes (Minikube)

[![Java](https://img.shields.io/badge/Java-27-ED8B00?logo=openjdk&logoColor=white)](https://openjdk.org/)
[![Spring Boot](https://img.shields.io/badge/Spring%20Boot-3.x%20%2F%20Cloud-6DB33F?logo=springboot&logoColor=white)](https://spring.io/projects/spring-cloud)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)](https://docs.docker.com/compose/)
[![Docker Hub](https://img.shields.io/badge/Docker%20Hub-amendil-2496ED?logo=docker&logoColor=white)](https://hub.docker.com/repositories/amendil)
[![Kubernetes](https://img.shields.io/badge/Kubernetes-Minikube-326CE5?logo=kubernetes&logoColor=white)](https://minikube.sigs.k8s.io/)

## Introduction

Ce projet a pour objectif de maîtriser l'ensemble du cycle de vie moderne d'une application distribuée, depuis le découpage d'un monolithe jusqu'à son déploiement sur un orchestrateur de conteneurs. À travers deux travaux pratiques complémentaires, une plateforme e-commerce a été transformée en une architecture microservices autonome :

+ Le TP-01 (Docker & Docker Compose) vise à isoler chaque domaine métier (Catalogue, Commande, Paiement) avec sa propre base de données, à conteneuriser les six services Spring Boot/Cloud et à automatiser leur orchestration locale sur un réseau isolé.

+ Le TP-02 (Kubernetes / Minikube) transpose cette architecture vers un environnement Cloud-Native déclaratif, afin d'assurer la haute disponibilité, la gestion externalisée des secrets, la persistance des données, l'auto-réparation (self-healing), l'exposition externe sécurisée via Ingress et la montée en charge horizontale.

---

## Table des matières

1. [Vue d'ensemble & Architecture du système](#1-vue-densemble--architecture-du-système)
2. [Arborescence du dépôt](#2-arborescence-du-dépôt)
3. [TP-01 : Migration du Monolithe vers Microservices & Docker Compose (Parties 1 à 18)](#3-tp-01--migration-du-monolithe-vers-microservices--docker-compose-parties-1-à-18)
4. [TP-02 : Orchestration Cloud-Native sur Kubernetes / Minikube (Phases 1 à 12)](#4-tp-02--orchestration-cloud-native-sur-kubernetes--minikube-phases-1-à-12)
5. [Ingénierie & Résolution de problèmes (Troubleshooting)](#5-ingénierie--résolution-de-problèmes-troubleshooting)
6. [Compétences Techniques & Retour d'Expérience](#6-compétences-techniques--retour-dexpérience)

---

## 1. Vue d'ensemble & Architecture du système

```text
                                 [ Client Externe ]
                                         │
                        (Host: microservices.local / :80)
                                         ▼
                        ┌─────────────────────────────────┐
                        │     NGINX Ingress Controller    │
                        └────────────────┬────────────────┘
                                         │
                                         ▼
                        ┌─────────────────────────────────┐
                        │         gateway-service         │
                        │     Spring Cloud Gateway :9000  │
                        └──┬─────────────┬─────────────┬──┘
                           │             │             │
            ┌──────────────┘             │             └──────────────┐
            ▼                            ▼                            ▼
┌───────────────────────┐    ┌───────────────────────┐    ┌───────────────────────┐
│   catalogue-service   │    │   commande-service    │    │   paiement-service    │
│    Spring Boot :8081  │◄───│    Spring Boot :8082  │◄───│    Spring Boot :8083  │
│     (2 réplicas)      │    │     (OpenFeign)       │    │     (OpenFeign)       │
└───────────┬───────────┘    └───────────┬───────────┘    └───────────┬───────────┘
            │                            │                            │
            ▼                            ▼                            ▼
┌───────────────────────┐    ┌───────────────────────┐    ┌───────────────────────┐
│     catalogue-db      │    │      commande-db      │    │      paiement-db      │
│  PostgreSQL 16 :5432  │    │  PostgreSQL 16 :5432  │    │  PostgreSQL 16 :5432  │
│  PVC: catalogue-pvc   │    │  PVC: commande-pvc    │    │  PVC: paiement-pvc    │
└───────────────────────┘    └───────────────────────┘    └───────────────────────┘

      ▲                                  ▲                                  ▲
      └──────────────────┬───────────────┴──────────────────────────────────┘
                         │ (Enregistrement IP & Configuration centralisée)
        ┌────────────────┴────────────────┐
        ▼                                 ▼
┌───────────────────────┐       ┌───────────────────────┐
│   discovery-service   │       │    config-service     │
│  Netflix Eureka :8761 │       │  Config Server :8888  │
└───────────────────────┘       └───────────────────────┘
```

### Cartographie des 6 Microservices & 3 Bases Isolées

| Composant | Dossier / Image Docker | Port | Rôle architectural | Dépendances & Persistance |
| :--- | :--- | :---: | :--- | :--- |
| **`discovery-service`** | `descovery-service/` (`discovery-service:1.0`) | `8761` | Annuaire dynamique des instances (Netflix Eureka Server) | Aucune (démarré en premier) |
| **`config-service`** | `config-service/` (`config-service:1.0`) | `8888` | Serveur de configuration centralisée (profil `native`) | S'enregistre auprès d'Eureka |
| **`gateway-service`** | `gateway-service/` (`gateway-service:1.0`) | `9000` | Point d'entrée API unique & équilibrage de charge | Routage dynamique `lb://` via Eureka |
| **`catalogue-service`** | `catalogue-service/` (`catalogue-service:1.0`) | `8081` | Gestion du catalogue produits et des stocks | Base dédiée `catalogue_db` (PostgreSQL 16) |
| **`commande-service`** | `commande-service/` (`commande-service:1.0`) | `8082` | Gestion des commandes clients | Base `commande_db` + client **OpenFeign** vers `catalogue-service` |
| **`paiement-service`** | `paiement-service/` (`paiement-service:1.0`) | `8083` | Traitement et validation des paiements | Base `paiement_db` + client **OpenFeign** vers `commande-service` |

---

## 2. Arborescence du dépôt

```text
.
├── catalogue-service/          # Microservice Catalogue (REST /api/v1/produits, JPA, Dockerfile)
├── commande-service/           # Microservice Commande (REST /api/v1/commandes, OpenFeign, Dockerfile)
├── paiement-service/           # Microservice Paiement (REST /api/v1/paiements, OpenFeign, Dockerfile)
├── gateway-service/            # API Gateway Spring Cloud (port 9000, Dockerfile)
├── descovery-service/          # Serveur Netflix Eureka (port 8761, Dockerfile)
├── config-service/             # Spring Cloud Config Server & configurations/*.properties (port 8888)
├── docker-compose.yml          # Orchestration complète Docker (9 conteneurs, healthchecks, 3 volumes)
├── k8s/                        # Manifestes déclaratifs Kubernetes (TP-02)
│   ├── 00-configmap-secret.yaml
│   ├── 00-postgres-catalogue.yaml
│   ├── 00-postgres-commande.yaml
│   ├── 00-postgres-paiement.yaml
│   ├── 01-discovery-service.yaml
│   ├── 02-config-service.yaml
│   ├── 03-catalogue-service.yaml
│   ├── 04-commande-service.yaml
│   ├── 05-paiement-service.yaml
│   ├── 06-gateway-service.yaml
│   └── 07-ingress.yaml
└── README.md
```

---

## 3. TP-01 : Migration du Monolithe vers Microservices & Docker Compose (Parties 1 à 18)

### Parties 1 à 7 — Analyse du monolithe et conception de l'architecture cible
* **Diagnostic du monolithe initial :** Projet multi-modules Maven avec POM parent commun, couplage fort via un module partagé (`common`/`shared`) et une base PostgreSQL unique `ecommerce` sur le port `5433`.
* **Architecture cible découplée :** Découpage selon le pattern *Database per Service* en 6 applications autonomes, 3 bases PostgreSQL isolées (`catalogue_db`, `commande_db`, `paiement_db`), communications synchrones via **OpenFeign** et endpoints REST versionnés (`/api/v1/...`).

### Partie 8 — Création, migration et compilation des 6 applications Spring Boot indépendantes
Génération individuelle des 6 projets via Spring Initializr (`start.spring.io`) sans POM parent commun, migration des couches métier (`controller`, `service`, `domain`, `repository`, `dto`, `client`, `exception`) et compilation autonome :
```bash
# Compiler et packager indépendamment chacun des 6 microservices
for dir in descovery-service config-service gateway-service catalogue-service commande-service paiement-service; do
  (cd "$dir" && mvn clean package -DskipTests)
done

# Vérifier les archives .jar générées
ls -lh *-service/target/*.jar
```

### Parties 9 à 11 — Infrastructure Spring Cloud, Bases Isolées (Port 5433) & Tests API
* Configuration du serveur **Eureka** (`8761`), du **Config Server** (`8888`, profil `native` exposant `configurations/*.properties`) et de l'**API Gateway** (`9000`).
* Lancement d'une instance PostgreSQL 16 sur le port `5433` et création des trois bases dédiées (`catalogue_db`, `commande_db`, `paiement_db`), suivi de la validation des endpoints en direct et via la Gateway :
```bash
# 1. Démarrer PostgreSQL sur le port 5433 et créer les 3 bases isolées
docker run -d --name postgres-tp \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=root \
  -p 5433:5432 \
  postgres:16

docker exec -it postgres-tp psql -U postgres -c "CREATE DATABASE catalogue_db;"
docker exec -it postgres-tp psql -U postgres -c "CREATE DATABASE commande_db;"
docker exec -it postgres-tp psql -U postgres -c "CREATE DATABASE paiement_db;"

# 2. Après démarrage des 6 applications Spring Boot, vérifier Eureka, Config Server et la Gateway
curl -i http://localhost:8761/eureka/apps
curl -i http://localhost:8888/catalogue-service/default
curl -i http://localhost:9000/api/v1/produits
curl -i http://localhost:9000/api/v1/commandes
curl -i http://localhost:9000/api/v1/paiements
```

### Parties 12 & 13 — Conteneurisation unitaire (`Dockerfile`) et build des images `:1.0`
Création d'un `Dockerfile` dédié par service (`FROM eclipse-temurin:27-jre`) et construction des 6 images locales taguées `:1.0` :
```bash
# Vérifier les 6 Dockerfile
head -n 10 */Dockerfile

# Construire les 6 images Docker taguées :1.0
docker build -t discovery-service:1.0 ./descovery-service
docker build -t config-service:1.0 ./config-service
docker build -t gateway-service:1.0 ./gateway-service
docker build -t catalogue-service:1.0 ./catalogue-service
docker build -t commande-service:1.0 ./commande-service
docker build -t paiement-service:1.0 ./paiement-service

# Comparer les tailles et tags des images générées
docker images | grep ":1.0"
```

### Partie 14 — Exécution individuelle des conteneurs sur un réseau Docker dédié
Création du réseau bridge `microservices-net` pour permettre la résolution DNS inter-conteneurs (à la place de `localhost`) et démarrage ordonné via `docker run` :
```bash
# 1. Créer le réseau Docker applicatif et y connecter PostgreSQL
docker network create microservices-net
docker network connect microservices-net postgres-tp

# 2. Lancer l'infrastructure (Discovery puis Config)
docker run -d --name discovery-service --network microservices-net -p 8761:8761 discovery-service:1.0
docker run -d --name config-service --network microservices-net -p 8888:8888 config-service:1.0

# 3. Lancer les 3 services métier connectés à Eureka, Config Server et leurs bases dédiées
docker run -d --name catalogue-service --network microservices-net -p 8081:8081 \
  -e SPRING_CONFIG_IMPORT=optional:configserver:http://config-service:8888 \
  -e EUREKA_CLIENT_SERVICEURL_DEFAULTZONE=http://discovery-service:8761/eureka/ \
  -e SPRING_DATASOURCE_URL=jdbc:postgresql://postgres-tp:5432/catalogue_db \
  catalogue-service:1.0

docker run -d --name commande-service --network microservices-net -p 8082:8082 \
  -e SPRING_CONFIG_IMPORT=optional:configserver:http://config-service:8888 \
  -e EUREKA_CLIENT_SERVICEURL_DEFAULTZONE=http://discovery-service:8761/eureka/ \
  -e SPRING_DATASOURCE_URL=jdbc:postgresql://postgres-tp:5432/commande_db \
  commande-service:1.0

docker run -d --name paiement-service --network microservices-net -p 8083:8083 \
  -e SPRING_CONFIG_IMPORT=optional:configserver:http://config-service:8888 \
  -e EUREKA_CLIENT_SERVICEURL_DEFAULTZONE=http://discovery-service:8761/eureka/ \
  -e SPRING_DATASOURCE_URL=jdbc:postgresql://postgres-tp:5432/paiement_db \
  paiement-service:1.0

# 4. Lancer la Gateway et vérifier les conteneurs, journaux et API
docker run -d --name gateway-service --network microservices-net -p 9000:9000 \
  -e SPRING_CONFIG_IMPORT=optional:configserver:http://config-service:8888 \
  -e EUREKA_CLIENT_SERVICEURL_DEFAULTZONE=http://discovery-service:8761/eureka/ \
  gateway-service:1.0

docker ps
docker logs --tail 15 gateway-service
curl -i http://localhost:9000/api/v1/produits

# Nettoyer les conteneurs manuels avant de passer à Docker Compose
docker rm -f discovery-service config-service catalogue-service commande-service paiement-service gateway-service postgres-tp
```

### Partie 15 — Orchestration multi-conteneurs (`docker-compose.yml`)
Orchestration automatisée sur le réseau interne `microservices-net` avec `depends_on` :
```bash
docker compose version
docker compose up -d
docker compose ps

curl -i http://localhost:8761/eureka/apps
curl -i http://localhost:8888/catalogue-service/default
curl -i http://localhost:9000/api/v1/produits
curl -i http://localhost:9000/api/v1/commandes
curl -i http://localhost:9000/api/v1/paiements
```

### Partie 16 — Persistance et isolation complète des bases PostgreSQL
Déploiement de 3 instances `postgres:16` dédiées (`catalogue-db`, `commande-db`, `paiement-db`) adossées à 3 volumes nommés (`catalogue_data`, `commande_data`, `paiement_data`) :
```bash
# Insérer un produit via la Gateway
curl -i -X POST http://localhost:9000/api/v1/produits \
  -H "Content-Type: application/json" \
  -d '{"nom":"Clavier Mecanique","description":"Switch Brown","prix":89.90,"quantiteStock":15}'

# Arrêter et recréer tous les conteneurs (sans -v pour conserver les volumes)
docker compose down
docker compose up -d

# Vérifier les volumes persistants et la conservation des données en base
docker volume ls | grep -E "DRIVER|data"
curl -i http://localhost:9000/api/v1/produits
```

### Partie 17 — Supervision Actuator, healthchecks et résilience
Exposition de `/actuator/health`, ajout de `healthcheck` avec `condition: service_healthy` dans `docker-compose.yml` et test de tolérance aux pannes :
```bash
# Contrôler la santé d'un microservice et des 9 conteneurs
curl -s http://localhost:8081/actuator/health
docker compose ps

# Simuler l'arrêt puis le redémarrage de catalogue-service et observer Eureka
docker compose stop catalogue-service
curl -s http://localhost:8761/eureka/apps | grep -o "<app>[^<]*</app>"

docker compose start catalogue-service
sleep 15
curl -s http://localhost:8761/eureka/apps | grep -o "<app>[^<]*</app>"

# Consulter les journaux agrégés de toute la stack
docker compose logs --tail=20
```

### Partie 18 — Mode développement (`--build`) et arrêt propre sans suppression des volumes
```bash
# Reconstruire automatiquement les 6 images et redémarrer la stack
docker compose up -d --build
docker compose ps

# Arrêter les conteneurs et le réseau tout en conservant les volumes de données (sans -v)
docker compose down
docker volume ls | grep -E "DRIVER|data"
```

---

## 4. TP-02 : Orchestration Cloud-Native sur Kubernetes / Minikube (Phases 1 à 12)

### Phase 1 — Analyse de l'architecture issue du TP-01
Contrôle des artefacts Maven, des `Dockerfile` et des configurations centralisées avant migration vers Kubernetes :
```bash
mkdir -p k8s
for dir in descovery-service config-service gateway-service catalogue-service commande-service paiement-service; do
  ls -lh "$dir/pom.xml" "$dir/Dockerfile"
done
ls -lh config-service/src/main/resources/configurations/
```

### Phase 2 — Préparation de l'environnement Kubernetes
Vérification des outils (`docker`, `minikube`, `kubectl`) avec le pilote Docker sans mode privilégié :
```bash
docker --version
minikube version
kubectl version --client
```

### Phase 3 — Création du cluster Kubernetes local
Démarrage du nœud *control-plane* Minikube et inspection des composants système (`kube-apiserver`, `etcd`, `coredns`) :
```bash
minikube start --driver=docker
kubectl get nodes
kubectl get pods -A
```

### Phase 4 — Installation et utilisation du Kubernetes Dashboard
Activation des modules `dashboard` et `metrics-server` pour l'observabilité des ressources du cluster :
```bash
minikube addons enable dashboard
minikube addons enable metrics-server
minikube dashboard
```

### Phase 5 — Préparation et chargement des images Docker dans Minikube
Importation des 6 images taguées `:1.0` dans le registre interne du nœud Minikube (couplé à `imagePullPolicy: IfNotPresent`) :
```bash
for img in discovery-service:1.0 config-service:1.0 gateway-service:1.0 catalogue-service:1.0 commande-service:1.0 paiement-service:1.0; do
  minikube image load "$img"
done

minikube image ls | grep ":1.0"
```

### Phases 6, 7 & 8 — Manifests Kubernetes, communication interservices & persistance PostgreSQL
* **Phase 6 (`k8s/01` à `k8s/06`) :** Déclaration des `Deployment` et `Service` (`ClusterIP`) des 6 microservices avec `readinessProbe` et `livenessProbe`.
* **Phase 7 (Service Discovery & DNS) :** Configuration des URLs internes DNS (`http://discovery-service:8761/eureka/`, `http://config-service:8888`) et activation de `--eureka.instance.prefer-ip-address=true` afin qu'Eureka enregistre l'IP routable des Pods plutôt que leur hostname aléatoire.
* **Phase 8 (`k8s/00-*`) :** Externalisation de la configuration dans `ConfigMap` (`app-config`), des identifiants dans `Secret` (`db-secret`), et création de 3 `PersistentVolumeClaim` (`1Gi`) pour `catalogue-db`, `commande-db` et `paiement-db`.
```bash
# Appliquer l'infrastructure (ConfigMap, Secret, PVC, PostgreSQL) et les 6 microservices
kubectl apply -f k8s/00-configmap-secret.yaml
kubectl apply -f k8s/00-postgres-catalogue.yaml -f k8s/00-postgres-commande.yaml -f k8s/00-postgres-paiement.yaml
kubectl apply -f k8s/01-discovery-service.yaml -f k8s/02-config-service.yaml
kubectl apply -f k8s/03-catalogue-service.yaml -f k8s/04-commande-service.yaml -f k8s/05-paiement-service.yaml -f k8s/06-gateway-service.yaml
```

### Phase 9 — Déploiement et validation fonctionnelle de l'architecture
Contrôle de disponibilité des 9 Pods (`1/1 Running`) et tests transactionnels bout en bout via `gateway-service` :
```bash
kubectl get pods,svc,pvc,configmaps,secrets

# Test des 3 routes via port-forward sur gateway-service
kubectl port-forward svc/gateway-service 9000:9000 &
PF_PID=$!
sleep 3

curl -i -X POST http://localhost:9000/api/v1/produits \
  -H "Content-Type: application/json" \
  -d '{"nom":"Ordinateur portable","description":"Ordinateur portable professionnel","prix":999.99,"quantiteStock":50}'

curl -i -X POST http://localhost:9000/api/v1/commandes \
  -H "Content-Type: application/json" \
  -d '{"lignes":[{"produitId":1,"quantite":2}]}'

curl -i -X POST http://localhost:9000/api/v1/paiements \
  -H "Content-Type: application/json" \
  -d '{"commandeId":1,"modePaiement":"CARTE_BANCAIRE"}'

kill $PF_PID
```

### Phase 10 — Exposition externe avec NGINX Ingress (`k8s/07-ingress.yaml`)
Activation du contrôleur Ingress et routage externe HTTP sur `microservices.local` vers `gateway-service:9000` (sans exposition directe des microservices) :
```bash
minikube addons enable ingress
kubectl apply -f k8s/07-ingress.yaml
kubectl get ingress

# Validation externe sans port-forward
MINIKUBE_IP=$(minikube ip)
curl -i -H "Host: microservices.local" http://$MINIKUBE_IP/api/v1/produits
curl -i -H "Host: microservices.local" http://$MINIKUBE_IP/api/v1/commandes
curl -i -H "Host: microservices.local" http://$MINIKUBE_IP/api/v1/paiements
```

### Phase 11 — Observabilité, résilience (*Self-Healing*) et montée en charge horizontale
```bash
# 1. Observabilité : logs et inspection d'un Pod
kubectl logs deployment/gateway-service --tail=15
kubectl describe pod -l app=catalogue-service | tail -n 15

# 2. Auto-guérison (Self-Healing) d'une base PostgreSQL et d'un microservice
kubectl delete pod -l app=catalogue-db
kubectl wait --for=condition=ready pod -l app=catalogue-db --timeout=60s

kubectl delete pod -l app=catalogue-service
kubectl wait --for=condition=ready pod -l app=catalogue-service --timeout=60s

# 3. Montée en charge horizontale : passer catalogue-service à 2 réplicas
kubectl scale deployment/catalogue-service --replicas=2
kubectl rollout status deployment/catalogue-service
kubectl get pods -l app=catalogue-service

# Vérifier l'enregistrement des 2 instances dans Eureka et l'accès via Ingress
kubectl port-forward svc/discovery-service 8761:8761 &
PF_PID=$!
sleep 2
curl -s http://localhost:8761/eureka/apps/CATALOGUE-SERVICE | grep -o "<instanceId>[^<]*</instanceId>"
kill $PF_PID

curl -i -H "Host: microservices.local" http://$(minikube ip)/api/v1/produits
```

### Phase 12 — Nettoyage et arrêt contrôlé de l'environnement
Suppression des ressources applicatives déployées tout en conservant les volumes persistants (`PVC`), puis arrêt propre du cluster Minikube :
```bash
# Supprimer les déploiements, services applicatifs et l'Ingress (sans supprimer les PVC)
kubectl delete deployment --all
kubectl delete ingress microservices-ingress
kubectl delete service catalogue-service commande-service paiement-service gateway-service discovery-service config-service catalogue-db commande-db paiement-db

# Contrôler l'état des Pods et la conservation des PVC
kubectl get pods
kubectl get pvc

# Arrêter proprement le cluster Minikube
minikube stop
minikube status
```

---

## 5. Ingénierie & Résolution de problèmes (Troubleshooting)

Ce projet a permis d'identifier et de résoudre plusieurs problématiques concrètes liées à la migration d'applications Spring Cloud vers Kubernetes :

| Problème rencontré | Diagnostic technique | Solution implémentée |
| :--- | :--- | :--- |
| **`UnknownHostException` sur les noms de Pods dans Eureka** | Par défaut, Eureka enregistre le hostname du Pod (`catalogue-service-xxxx`). Or, le DNS interne de Kubernetes résout uniquement le nom du `Service` ou l'IP directe du Pod. | Ajout du paramètre `--eureka.instance.prefer-ip-address=true` sur chaque microservice métier afin d'enregistrer l'IP routable du Pod dans Eureka. |
| **`CrashLoopBackOff` dû aux sondes HTTP `/actuator/health` (`404`)** | Les endpoints Spring Boot Actuator n'étant pas exposés sur le port applicatif dans l'image initiale, les sondes `httpGet` provoquaient le redémarrage en boucle des conteneurs. | Remplacement des sondes HTTP par des sondes **`tcpSocket`** ciblant directement le port d'écoute Tomcat (`8081`, `8082`, `8083`, `9000`) avec ajustement des délais initiaux. |
| **Collision de variables d'environnement Kubernetes (`*_PORT`)** | Kubernetes injecte automatiquement des variables d'environnement `<SERVICE_NAME>_PORT` (ex. `tcp://10.98.x.x:8081`), pouvant entrer en conflit avec Spring Boot. | Surcharge explicite des arguments de démarrage Spring Boot (`--server.port=...`, `--spring.datasource.url=...`) dans les manifests `Deployment`. |
| **Erreur `500` lors des appels OpenFeign inter-services** | Délai de propagation du cache Eureka côté Gateway et absence de données initiales en base lors des premiers tests en cascade. | Synchronisation des cycles de rafraîchissement Eureka et exécution séquentielle des scénarios de création (Produit $\rightarrow$ Commande $\rightarrow$ Paiement). |

---

## 6. Compétences Techniques & Retour d'Expérience

* **Architecture Microservices :** Découplage fonctionnel, *Database-per-Service*, API Gateway, Service Discovery (Eureka), Configuration externalisée (Config Server) et communication inter-services synchrone (OpenFeign).
* **Conteneurisation & Docker Compose :** Rédaction de `Dockerfile` optimisés, gestion des réseaux bridge DNS, ordonnancement par `healthcheck` et persistance par volumes nommés.
* **Orchestration Kubernetes :** Modélisation déclarative (`Deployment`, `ClusterIP`, `ConfigMap`, `Secret`, `PVC`, `Ingress`), résolution DNS interne et enregistrement par IP dans Eureka, probes de santé, auto-guérison (*self-healing*) et montée en charge horizontale (*horizontal scaling*).