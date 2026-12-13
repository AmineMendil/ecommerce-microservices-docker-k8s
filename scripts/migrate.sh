#!/bin/bash

# Arrête immédiatement l'exécution du script en cas d'erreur sur une commande
set -e

# Se place automatiquement dans le dossier parent (tp-01-microservice-cible
cd "$(dirname "$0")/.."

# Définition du chemin source vers le répertoire main du projet monolithique initial (univ)
SRC="$HOME/Bureau/ETUDE/UNIV-GUSTAVE-EIFFEL/MODULES/DEVOPS/Github/univ/src/main"

echo "=== Début de la migration des classes métier ==="

# ------------------------------------------------------------------------------
# 1. MIGRATION DU SERVICE CATALOGUE
# ------------------------------------------------------------------------------
echo "[1/4] Copie et adaptation de catalogue-service..."
# Copie récursive de tous les sous-packages (config, controller, domain, dto, exception, repository, service)
cp -r "$SRC/java/com/ecommerce/univ/catalogue/"* catalogue-service/src/main/java/com/tpmigration/catalogueservice/
# Parcourt tous les fichiers .java copiés et remplace l'ancien nom de package par le nouveau
find catalogue-service/src/main/java -name "*.java" -exec sed -i 's/com\.ecommerce\.univ\.catalogue/com.tpmigration.catalogueservice/g' {} +

# ------------------------------------------------------------------------------
# 2. MIGRATION DU SERVICE COMMANDE
# ------------------------------------------------------------------------------
echo "[2/4] Copie et adaptation de commande-service..."
# Copie récursive des sous-packages (y compris le client Feign vers catalogue)
cp -r "$SRC/java/com/ecommerce/univ/commande/"* commande-service/src/main/java/com/tpmigration/commandeservice/
# Mise à jour de toutes les déclarations 'package' et 'import' dans commande-service
find commande-service/src/main/java -name "*.java" -exec sed -i 's/com\.ecommerce\.univ\.commande/com.tpmigration.commandeservice/g' {} +

# ------------------------------------------------------------------------------
# 3. MIGRATION DU SERVICE PAIEMENT
# ------------------------------------------------------------------------------
echo "[3/4] Copie et adaptation de paiement-service..."
# Copie récursive des sous-packages (y compris le client Feign vers commande)
cp -r "$SRC/java/com/ecommerce/univ/paiement/"* paiement-service/src/main/java/com/tpmigration/paiementservice/
# Mise à jour de toutes les déclarations 'package' et 'import' dans paiement-service
find paiement-service/src/main/java -name "*.java" -exec sed -i 's/com\.ecommerce\.univ\.paiement/com.tpmigration.paiementservice/g' {} +

# ------------------------------------------------------------------------------
# 4. MIGRATION DE GATEWAY-SERVICE ET DES CONFIGURATIONS CENTRALISÉES
# ------------------------------------------------------------------------------
echo "[4/4] Copie des configurations Gateway et Config Server..."
# Copie la configuration spécifique (ex: EurekaTransportConfig) dans gateway-service
cp -r "$SRC/java/com/ecommerce/univ/gateway/"* gateway-service/src/main/java/com/tpmigration/gatewayservice/
# Adaptation des packages dans gateway-service
find gateway-service/src/main/java -name "*.java" -exec sed -i 's/com\.ecommerce\.univ\.gateway/com.tpmigration.gatewayservice/g' {} +

# Crée le dossier cible dans config-service s'il n'existe pas encore (-p évite une erreur s'il existe déjà)
mkdir -p config-service/src/main/resources/configurations
# Copie les fichiers .properties de chaque microservice dans le dépôt centralisé de config-service
cp "$SRC/resources/configurations/"* config-service/src/main/resources/configurations/

echo "=== Migration terminée avec succès ! ==="
