#!/bin/bash
# Fix permissions for NAS docker containers
# Run this script on your NAS server (not via SMB)

# Base path - change if you use a different path
DATA_PATH="${DATA_PATH:-/home/Auryn/nas_data}"

# UID and GID for the containers
# You may need to adjust these to match your user on the server
TARGET_UID=501
TARGET_GID=20

echo "Fixing permissions for: $DATA_PATH"
echo "Setting ownership to UID:GID = $TARGET_UID:$TARGET_GID"
echo ""

# Check if directory exists
if [ ! -d "$DATA_PATH" ]; then
    echo "ERROR: Directory $DATA_PATH does not exist!"
    exit 1
fi

# Fix ownership
echo "Changing ownership..."
sudo chown -R $TARGET_UID:$TARGET_GID "$DATA_PATH"

# Fix permissions
echo "Setting directory permissions to 755..."
sudo find "$DATA_PATH" -type d -exec chmod 755 {} \;

echo "Setting file permissions to 644..."
sudo find "$DATA_PATH" -type f -exec chmod 644 {} \;

echo ""
echo "Permissions fixed! Verify with:"
echo "ls -la $DATA_PATH"
