#!/bin/sh
# One-time Tailscale setup script
# Run this once to configure Tailscale and set up persistent HTTPS/TCP forwarding
# Setup guide for tailscale: https://tailscale.com/kb/1174/install-debian-bookworm

# Start Tailscale
sudo tailscale up

# Configure HTTPS serves (persistent with --bg)
sudo tailscale serve --https 443 --bg localhost:8096   # Jellyfin
sudo tailscale serve --https 5055 --bg localhost:5055  # Jellyseerr

# Configure SMB/CIFS forwarding
sudo tailscale serve --tcp 445 --bg tcp://localhost:445

echo "Tailscale setup complete!"
echo "Services configured:"
echo "  - Jellyfin: https://<hostname>.ts.net"
echo "  - Jellyseerr: https://<hostname>.ts.net:5055"
echo "  - SMB: smb://<tailscale-ip>/"
echo ""
echo "Run 'tailscale serve status' to view active configurations"
