#!/bin/bash

# =============================================================================
# NAS Media Stack Automated Configuration Script
# =============================================================================
# This script automates the setup of service connections after docker-compose
# has started all containers. It will:
# 1. Wait for all services to be healthy
# 2. Extract auto-generated API keys from config files
# 3. Configure Prowlarr → Sonarr/Radarr connections
# 4. Configure Sonarr/Radarr → SABnzbd download client connections
# 5. Add root folders to Sonarr/Radarr
# 6. Add indexers to Prowlarr (if credentials provided in .env)
# 7. Configure Jellyseerr connections (optional)
#
# Usage: ./configure-services.sh
# =============================================================================

set -e  # Exit on error

# Load environment variables from .env
if [ -f .env ]; then
    export $(cat .env | grep -v '^#' | grep -v '^$' | xargs)
fi

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration paths (adjust if needed)
DATA_PATH=${DATA_PATH:-/home/Auryn/nas_data}
SONARR_CONFIG="$DATA_PATH/config/sonarr/config.xml"
RADARR_CONFIG="$DATA_PATH/config/radarr/config.xml"
PROWLARR_CONFIG="$DATA_PATH/config/prowlarr/config.xml"
SABNZBD_CONFIG="$DATA_PATH/config/sabnzbd/sabnzbd.ini"
SABNZBD_TEMPLATE="./config-templates/sabnzbd.ini"

# Service URLs (via gluetun for services using VPN)
SONARR_URL="http://localhost:8989"
RADARR_URL="http://localhost:7878"
PROWLARR_URL="http://localhost:9696"
SABNZBD_URL="http://localhost:8080"
JELLYSEERR_URL="http://localhost:5055"

# =============================================================================
# Helper Functions
# =============================================================================

print_header() {
    echo ""
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

wait_for_service() {
    local service_name=$1
    local url=$2
    local max_attempts=60
    local attempt=1

    print_info "Waiting for $service_name to be ready..."

    while [ $attempt -le $max_attempts ]; do
        if curl -s -f "$url" > /dev/null 2>&1; then
            print_success "$service_name is ready!"
            return 0
        fi
        echo -n "."
        sleep 2
        attempt=$((attempt + 1))
    done

    print_error "$service_name did not become ready in time"
    return 1
}

extract_api_key() {
    local config_file=$1
    local service_name=$2

    if [ ! -f "$config_file" ]; then
        print_error "Config file not found: $config_file"
        return 1
    fi

    # Extract API key from XML config
    local api_key=$(grep -oP '(?<=<ApiKey>)[^<]+' "$config_file" 2>/dev/null || echo "")

    if [ -z "$api_key" ]; then
        print_error "Could not extract API key for $service_name"
        return 1
    fi

    echo "$api_key"
}

extract_sabnzbd_api_key() {
    if [ ! -f "$SABNZBD_CONFIG" ]; then
        print_error "SABnzbd config file not found: $SABNZBD_CONFIG"
        return 1
    fi

    # Extract API key from INI config
    local api_key=$(grep -oP '(?<=api_key = )[^\s]+' "$SABNZBD_CONFIG" 2>/dev/null || echo "")

    if [ -z "$api_key" ]; then
        print_error "Could not extract SABnzbd API key"
        return 1
    fi

    echo "$api_key"
}

# =============================================================================
# Configuration Functions
# =============================================================================

configure_sabnzbd_from_template() {
    print_header "Step 1: Configure SABnzbd"

    # Check if SABnzbd config already exists and has a server configured
    if [ -f "$SABNZBD_CONFIG" ]; then
        if grep -q "^\[servers\]" "$SABNZBD_CONFIG" 2>/dev/null; then
            print_warning "SABnzbd already configured, skipping template application"
            return 0
        fi
    fi

    # Check if template exists
    if [ ! -f "$SABNZBD_TEMPLATE" ]; then
        print_warning "SABnzbd template not found at $SABNZBD_TEMPLATE"
        print_info "You'll need to configure SABnzbd manually via web UI at http://localhost:8080"
        return 0
    fi

    print_info "Applying SABnzbd configuration template..."

    # Stop SABnzbd container to apply config
    docker stop sabnzbd > /dev/null 2>&1

    # Create config directory if it doesn't exist
    mkdir -p "$(dirname "$SABNZBD_CONFIG")"

    # Substitute environment variables and copy template
    envsubst < "$SABNZBD_TEMPLATE" > "$SABNZBD_CONFIG"

    # Fix permissions
    chown ${PUID:-1000}:${PGID:-10} "$SABNZBD_CONFIG" 2>/dev/null || true

    # Restart SABnzbd
    docker start sabnzbd > /dev/null 2>&1

    print_success "SABnzbd configured from template"

    # Wait for it to come back up
    sleep 5
    wait_for_service "SABnzbd" "$SABNZBD_URL/sabnzbd/api?mode=version"
}

extract_all_api_keys() {
    print_header "Step 2: Extract API Keys"

    # Wait for all services to create their config files
    print_info "Waiting for services to generate config files..."
    sleep 10

    # Extract Sonarr API key
    SONARR_API_KEY=$(extract_api_key "$SONARR_CONFIG" "Sonarr")
    if [ $? -eq 0 ]; then
        print_success "Sonarr API Key: $SONARR_API_KEY"
    else
        print_error "Failed to extract Sonarr API key"
        return 1
    fi

    # Extract Radarr API key
    RADARR_API_KEY=$(extract_api_key "$RADARR_CONFIG" "Radarr")
    if [ $? -eq 0 ]; then
        print_success "Radarr API Key: $RADARR_API_KEY"
    else
        print_error "Failed to extract Radarr API key"
        return 1
    fi

    # Extract Prowlarr API key
    PROWLARR_API_KEY=$(extract_api_key "$PROWLARR_CONFIG" "Prowlarr")
    if [ $? -eq 0 ]; then
        print_success "Prowlarr API Key: $PROWLARR_API_KEY"
    else
        print_error "Failed to extract Prowlarr API key"
        return 1
    fi

    # Extract SABnzbd API key
    SABNZBD_API_KEY=$(extract_sabnzbd_api_key)
    if [ $? -eq 0 ]; then
        print_success "SABnzbd API Key: $SABNZBD_API_KEY"
    else
        print_error "Failed to extract SABnzbd API key"
        return 1
    fi

    return 0
}

add_sonarr_root_folder() {
    print_header "Step 3: Add Sonarr Root Folder"

    # Check if root folder already exists
    local existing=$(curl -s -H "X-Api-Key: $SONARR_API_KEY" "$SONARR_URL/api/v3/rootfolder" | grep -c '"/tv"' || echo "0")

    if [ "$existing" != "0" ]; then
        print_warning "Sonarr root folder /tv already exists, skipping"
        return 0
    fi

    print_info "Adding /tv root folder to Sonarr..."

    local response=$(curl -s -X POST "$SONARR_URL/api/v3/rootfolder" \
        -H "Content-Type: application/json" \
        -H "X-Api-Key: $SONARR_API_KEY" \
        -d '{"path":"/tv"}')

    if echo "$response" | grep -q '"path"'; then
        print_success "Sonarr root folder added successfully"
    else
        print_error "Failed to add Sonarr root folder: $response"
        return 1
    fi
}

add_radarr_root_folder() {
    print_header "Step 4: Add Radarr Root Folder"

    # Check if root folder already exists
    local existing=$(curl -s -H "X-Api-Key: $RADARR_API_KEY" "$RADARR_URL/api/v3/rootfolder" | grep -c '"/movies"' || echo "0")

    if [ "$existing" != "0" ]; then
        print_warning "Radarr root folder /movies already exists, skipping"
        return 0
    fi

    print_info "Adding /movies root folder to Radarr..."

    local response=$(curl -s -X POST "$RADARR_URL/api/v3/rootfolder" \
        -H "Content-Type: application/json" \
        -H "X-Api-Key: $RADARR_API_KEY" \
        -d '{"path":"/movies"}')

    if echo "$response" | grep -q '"path"'; then
        print_success "Radarr root folder added successfully"
    else
        print_error "Failed to add Radarr root folder: $response"
        return 1
    fi
}

add_sonarr_download_client() {
    print_header "Step 5: Configure Sonarr → SABnzbd"

    # Check if SABnzbd client already exists
    local existing=$(curl -s -H "X-Api-Key: $SONARR_API_KEY" "$SONARR_URL/api/v3/downloadclient" | grep -c '"sabnzbd"' || echo "0")

    if [ "$existing" != "0" ]; then
        print_warning "Sonarr already has SABnzbd configured, skipping"
        return 0
    fi

    print_info "Adding SABnzbd download client to Sonarr..."

    local response=$(curl -s -X POST "$SONARR_URL/api/v3/downloadclient" \
        -H "Content-Type: application/json" \
        -H "X-Api-Key: $SONARR_API_KEY" \
        -d "{
            \"enable\": true,
            \"protocol\": \"usenet\",
            \"priority\": 1,
            \"removeCompletedDownloads\": true,
            \"removeFailedDownloads\": true,
            \"name\": \"SABnzbd\",
            \"fields\": [
                {\"name\": \"host\", \"value\": \"gluetun\"},
                {\"name\": \"port\", \"value\": 8080},
                {\"name\": \"apiKey\", \"value\": \"$SABNZBD_API_KEY\"},
                {\"name\": \"tvCategory\", \"value\": \"tv\"},
                {\"name\": \"recentTvPriority\", \"value\": 0},
                {\"name\": \"olderTvPriority\", \"value\": 0},
                {\"name\": \"useSsl\", \"value\": false}
            ],
            \"implementationName\": \"SABnzbd\",
            \"implementation\": \"Sabnzbd\",
            \"configContract\": \"SabnzbdSettings\",
            \"tags\": []
        }")

    if echo "$response" | grep -q '"id"'; then
        print_success "Sonarr download client configured successfully"
    else
        print_error "Failed to configure Sonarr download client: $response"
        return 1
    fi
}

add_radarr_download_client() {
    print_header "Step 6: Configure Radarr → SABnzbd"

    # Check if SABnzbd client already exists
    local existing=$(curl -s -H "X-Api-Key: $RADARR_API_KEY" "$RADARR_URL/api/v3/downloadclient" | grep -c '"sabnzbd"' || echo "0")

    if [ "$existing" != "0" ]; then
        print_warning "Radarr already has SABnzbd configured, skipping"
        return 0
    fi

    print_info "Adding SABnzbd download client to Radarr..."

    local response=$(curl -s -X POST "$RADARR_URL/api/v3/downloadclient" \
        -H "Content-Type: application/json" \
        -H "X-Api-Key: $RADARR_API_KEY" \
        -d "{
            \"enable\": true,
            \"protocol\": \"usenet\",
            \"priority\": 1,
            \"removeCompletedDownloads\": true,
            \"removeFailedDownloads\": true,
            \"name\": \"SABnzbd\",
            \"fields\": [
                {\"name\": \"host\", \"value\": \"gluetun\"},
                {\"name\": \"port\", \"value\": 8080},
                {\"name\": \"apiKey\", \"value\": \"$SABNZBD_API_KEY\"},
                {\"name\": \"movieCategory\", \"value\": \"movies\"},
                {\"name\": \"recentMoviePriority\", \"value\": 0},
                {\"name\": \"olderMoviePriority\", \"value\": 0},
                {\"name\": \"useSsl\", \"value\": false}
            ],
            \"implementationName\": \"SABnzbd\",
            \"implementation\": \"Sabnzbd\",
            \"configContract\": \"SabnzbdSettings\",
            \"tags\": []
        }")

    if echo "$response" | grep -q '"id"'; then
        print_success "Radarr download client configured successfully"
    else
        print_error "Failed to configure Radarr download client: $response"
        return 1
    fi
}

add_prowlarr_sonarr_app() {
    print_header "Step 7: Configure Prowlarr → Sonarr"

    # Check if Sonarr app already exists
    local existing=$(curl -s -H "X-Api-Key: $PROWLARR_API_KEY" "$PROWLARR_URL/api/v1/applications" | grep -c '"sonarr"' || echo "0")

    if [ "$existing" != "0" ]; then
        print_warning "Prowlarr already has Sonarr configured, skipping"
        return 0
    fi

    print_info "Adding Sonarr application to Prowlarr..."

    local response=$(curl -s -X POST "$PROWLARR_URL/api/v1/applications" \
        -H "Content-Type: application/json" \
        -H "X-Api-Key: $PROWLARR_API_KEY" \
        -d "{
            \"name\": \"Sonarr\",
            \"syncLevel\": \"fullSync\",
            \"fields\": [
                {\"name\": \"prowlarrUrl\", \"value\": \"http://prowlarr:9696\"},
                {\"name\": \"baseUrl\", \"value\": \"http://gluetun:8989\"},
                {\"name\": \"apiKey\", \"value\": \"$SONARR_API_KEY\"},
                {\"name\": \"syncCategories\", \"value\": [5000,5030,5040,5045,5050]}
            ],
            \"implementationName\": \"Sonarr\",
            \"implementation\": \"Sonarr\",
            \"configContract\": \"SonarrSettings\",
            \"tags\": []
        }")

    if echo "$response" | grep -q '"id"'; then
        print_success "Prowlarr → Sonarr connection configured successfully"
    else
        print_error "Failed to configure Prowlarr → Sonarr: $response"
        return 1
    fi
}

add_prowlarr_radarr_app() {
    print_header "Step 8: Configure Prowlarr → Radarr"

    # Check if Radarr app already exists
    local existing=$(curl -s -H "X-Api-Key: $PROWLARR_API_KEY" "$PROWLARR_URL/api/v1/applications" | grep -c '"radarr"' || echo "0")

    if [ "$existing" != "0" ]; then
        print_warning "Prowlarr already has Radarr configured, skipping"
        return 0
    fi

    print_info "Adding Radarr application to Prowlarr..."

    local response=$(curl -s -X POST "$PROWLARR_URL/api/v1/applications" \
        -H "Content-Type: application/json" \
        -H "X-Api-Key: $PROWLARR_API_KEY" \
        -d "{
            \"name\": \"Radarr\",
            \"syncLevel\": \"fullSync\",
            \"fields\": [
                {\"name\": \"prowlarrUrl\", \"value\": \"http://prowlarr:9696\"},
                {\"name\": \"baseUrl\", \"value\": \"http://gluetun:7878\"},
                {\"name\": \"apiKey\", \"value\": \"$RADARR_API_KEY\"},
                {\"name\": \"syncCategories\", \"value\": [2000,2010,2020,2030,2040,2045,2050,2060,2070,2080]}
            ],
            \"implementationName\": \"Radarr\",
            \"implementation\": \"Radarr\",
            \"configContract\": \"RadarrSettings\",
            \"tags\": []
        }")

    if echo "$response" | grep -q '"id"'; then
        print_success "Prowlarr → Radarr connection configured successfully"
    else
        print_error "Failed to configure Prowlarr → Radarr: $response"
        return 1
    fi
}

add_nzbgeek_indexer() {
    print_header "Step 9: Add NZBGeek Indexer (Optional)"

    # Check if we have the API key in .env
    if [ -z "$NZBGEEK_API_KEY" ] || [ "$NZBGEEK_ENABLED" != "true" ]; then
        print_warning "NZBGeek API key not configured in .env, skipping"
        print_info "Add NZBGEEK_API_KEY to .env and set NZBGEEK_ENABLED=true to enable"
        return 0
    fi

    # Check if NZBGeek already exists
    local existing=$(curl -s -H "X-Api-Key: $PROWLARR_API_KEY" "$PROWLARR_URL/api/v1/indexer" | grep -c '"nzbgeek"' || echo "0")

    if [ "$existing" != "0" ]; then
        print_warning "NZBGeek indexer already exists in Prowlarr, skipping"
        return 0
    fi

    print_info "Adding NZBGeek indexer to Prowlarr..."

    local response=$(curl -s -X POST "$PROWLARR_URL/api/v1/indexer" \
        -H "Content-Type: application/json" \
        -H "X-Api-Key: $PROWLARR_API_KEY" \
        -d "{
            \"name\": \"NZBGeek\",
            \"enable\": true,
            \"priority\": 25,
            \"fields\": [
                {\"name\": \"baseUrl\", \"value\": \"https://api.nzbgeek.info\"},
                {\"name\": \"apiKey\", \"value\": \"$NZBGEEK_API_KEY\"}
            ],
            \"implementationName\": \"Newznab\",
            \"implementation\": \"Newznab\",
            \"configContract\": \"NewznabSettings\",
            \"protocol\": \"usenet\",
            \"tags\": []
        }")

    if echo "$response" | grep -q '"id"'; then
        print_success "NZBGeek indexer added successfully"
        print_info "Indexer will automatically sync to Sonarr and Radarr"
    else
        print_error "Failed to add NZBGeek indexer: $response"
        return 1
    fi
}

print_manual_steps() {
    print_header "Remaining Manual Steps"

    echo ""
    print_info "The following steps still require manual configuration:"
    echo ""
    echo "  1. Jellyfin Initial Setup:"
    echo "     - Visit: http://localhost:8096"
    echo "     - Create admin account"
    echo "     - Add media libraries (/media/tv, /media/movies)"
    echo ""
    echo "  2. Add Additional Indexers to Prowlarr:"
    echo "     - Visit: http://localhost:9696"
    echo "     - Add your indexers (NZBFinder, etc.)"
    echo "     - They will auto-sync to Sonarr/Radarr"
    echo ""
    echo "  3. Jellyseerr Setup (Optional):"
    echo "     - Visit: http://localhost:5055"
    echo "     - Connect to Jellyfin"
    echo "     - Import libraries"
    echo "     - Connect to Sonarr/Radarr"
    echo ""
    print_success "Automated configuration complete!"
    echo ""
}

# =============================================================================
# Main Execution
# =============================================================================

main() {
    print_header "NAS Media Stack Configuration Script"

    print_info "This script will configure inter-service connections automatically"
    echo ""

    # Check if docker-compose is running
    if ! docker ps | grep -q "gluetun"; then
        print_error "Services are not running. Please start with: docker-compose up -d"
        exit 1
    fi

    # Wait for all services to be ready
    print_header "Waiting for Services"
    wait_for_service "Gluetun/VPN" "$SABNZBD_URL/sabnzbd/api?mode=version" || exit 1
    wait_for_service "SABnzbd" "$SABNZBD_URL/sabnzbd/api?mode=version" || exit 1
    wait_for_service "Sonarr" "$SONARR_URL/api/v3/system/status" || exit 1
    wait_for_service "Radarr" "$RADARR_URL/api/v3/system/status" || exit 1
    wait_for_service "Prowlarr" "$PROWLARR_URL/api/v1/health" || exit 1

    print_success "All services are ready!"

    # Run configuration steps
    configure_sabnzbd_from_template
    extract_all_api_keys || exit 1
    add_sonarr_root_folder
    add_radarr_root_folder
    add_sonarr_download_client
    add_radarr_download_client
    add_prowlarr_sonarr_app
    add_prowlarr_radarr_app
    add_nzbgeek_indexer

    # Print remaining manual steps
    print_manual_steps
}

# Run main function
main
