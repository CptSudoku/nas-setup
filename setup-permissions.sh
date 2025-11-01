#!/bin/bash
# Setup script to run on your NAS server
# This will:
# 1. Create the directory structure
# 2. Set proper ownership
# 3. Display the UID/GID to use in docker-compose.yaml

# Base path
DATA_PATH="${DATA_PATH:-/home/Auryn/nas_data}"

echo "================================================"
echo "NAS Docker Setup - Permissions Configuration"
echo "================================================"
echo ""

# Get current user's UID and GID
CURRENT_UID=$(id -u)
CURRENT_GID=$(id -g)
CURRENT_USER=$(whoami)

echo "Current user: $CURRENT_USER"
echo "Current UID: $CURRENT_UID"
echo "Current GID: $CURRENT_GID"
echo ""

# Create directory structure
echo "Creating directory structure at: $DATA_PATH"
mkdir -p "$DATA_PATH"/{config/{jellyfin,jellyseerr,sonarr,radarr,sabnzbd,gluetun},cache/jellyfin,media/{movies,tv},downloads/{complete,incomplete}}

# Set ownership
echo "Setting ownership to $CURRENT_UID:$CURRENT_GID..."
chown -R "$CURRENT_UID:$CURRENT_GID" "$DATA_PATH"

# Set permissions
echo "Setting permissions..."
find "$DATA_PATH" -type d -exec chmod 755 {} \;
find "$DATA_PATH" -type f -exec chmod 644 {} \;

echo ""
echo "✅ Directory structure created and permissions set!"
echo ""
echo "================================================"
echo "IMPORTANT: Update your docker-compose.yaml"
echo "================================================"
echo ""
echo "In your docker-compose.yaml, update the PUID and PGID values to:"
echo ""
echo "  PUID=$CURRENT_UID"
echo "  PGID=$CURRENT_GID"
echo ""
echo "Current docker-compose.yaml has:"
echo "  PUID=501"
echo "  PGID=20"
echo ""
echo "These need to match your server's UID/GID!"
echo ""
echo "Verify the setup:"
echo "  ls -la $DATA_PATH"
