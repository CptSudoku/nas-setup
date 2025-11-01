# NAS Media Server Setup

A complete media server stack with Jellyfin, automated downloads, and VPN protection.

## Services

| Service | Port | Description | VPN Protected |
|---------|------|-------------|---------------|
| Jellyfin | 8096 | Media server and streaming | No |
| Jellyseerr | 5055 | Media request management | No |
| Sonarr | 8989 | TV show automation | Yes (via Gluetun) |
| Radarr | 7878 | Movie automation | Yes (via Gluetun) |
| SABnzbd | 8080 | Usenet downloader | Yes (via Gluetun) |
| Gluetun | 8888 | VPN client (NordVPN) | - |

## Directory Structure

The directory structure on your NAS server (default: `/home/Auryn/nas_data/`):

```
/home/Auryn/nas_data/
├── config/          # Application configurations
│   ├── jellyfin/
│   ├── jellyseerr/
│   ├── sonarr/
│   ├── radarr/
│   ├── sabnzbd/
│   └── gluetun/
├── cache/           # Jellyfin cache
│   └── jellyfin/
├── media/           # Your media library
│   ├── movies/      # Radarr stores movies here, Jellyfin reads from here
│   └── tv/          # Sonarr stores TV shows here, Jellyfin reads from here
└── downloads/       # Download directory
    ├── complete/    # Completed downloads
    └── incomplete/  # In-progress downloads
```

**Note:** If you're accessing via SMB (e.g., `/Volumes/personal_folder/`), that's just a mount point. The actual server path is `/home/Auryn/nas_data/`.

## Setup Instructions

### 0. Create Directory Structure on Server

First, ensure the directory structure exists on your server. SSH into your NAS and run:

```bash
mkdir -p /home/Auryn/nas_data/{config/{jellyfin,jellyseerr,sonarr,radarr,sabnzbd,gluetun},cache/jellyfin,media/{movies,tv},downloads/{complete,incomplete}}
```

Verify the structure was created:
```bash
tree -L 3 /home/Auryn/nas_data
```

Fix permissions:
```bash
sudo chown -R $(id -u):$(id -g) /home/Auryn/nas_data
```

### 1. Setup Docker Permissions

Add your user to the docker group so you can run docker commands without sudo:

```bash
sudo usermod -aG docker $USER
```

**Important:** Log out and log back in via SSH for this change to take effect:

```bash
exit
# Then SSH back in
ssh Auryn@your-nas-ip
```

Verify docker access works:
```bash
docker ps
```

If this works without `sudo`, you're ready to continue!

### 2. Configure Base Path (Optional)

The default data path is `/home/Auryn/nas_data/`. To change it, edit the `.env` file:

```bash
nano .env
```

Change the `DATA_PATH` variable to your preferred location:
```
DATA_PATH=/your/custom/path
```

### 3. Configure NordVPN Service Credentials

**IMPORTANT:** You need **Service Credentials** (username/password), NOT the access token!

Edit the `.env` file and add your NordVPN service credentials:

```bash
nano .env
```

1. Go to https://my.nordaccount.com/dashboard/nordvpn/
2. Click **"Set up NordVPN manually"**
3. Scroll down to find **"Service credentials"** section (NOT "Access token")
4. You'll see a username (looks like: `aBcDeFgHiJkLmNoPqRsTuV`) and password
5. Copy those values and set them in `.env`:
   ```
   NORDVPN_SERVICE_USERNAME=your_service_username
   NORDVPN_SERVICE_PASSWORD=your_service_password
   ```

**Note:**
- Service credentials are different from your NordVPN account login
- These are specifically for manual OpenVPN/IKEv2 setup
- The "Access Token" is for apps/API and won't work with Gluetun

### 4. (Optional) Customize Configuration

If you need to change the VPN server location, edit `docker-compose.yaml`:

```yaml
gluetun:
  environment:
    - SERVER_COUNTRIES=Netherlands  # Change to your preferred country
```

Available countries: https://github.com/qdm12/gluetun-wiki/blob/main/setup/providers/nordvpn.md

### 5. Start the Services

```bash
# Start all services
docker-compose up -d

# View logs
docker-compose logs -f

# View specific service logs
docker-compose logs -f gluetun
docker-compose logs -f jellyfin
```

### 6. Verify VPN Connection

Check that Gluetun connected successfully:

```bash
docker-compose logs gluetun | grep "ip"
```

You should see your VPN IP address, not your real IP.

### 7. Initial Configuration

#### Jellyfin (http://localhost:8096)
1. Complete the setup wizard
2. Add media libraries:
   - Movies: `/media/movies`
   - TV Shows: `/media/tv`
3. Configure your preferences

#### SABnzbd (http://localhost:8080)
1. Complete the setup wizard
2. Configure your Usenet provider
3. Set download folders:
   - Temporary Download Folder: `/incomplete-downloads`
   - Completed Download Folder: `/downloads/complete`
4. Under "Categories", ensure TV and Movies categories save to `/downloads/complete`

#### Sonarr (http://localhost:8989)
1. Complete setup wizard
2. Settings → Media Management:
   - Root Folder: `/tv`
3. Settings → Download Clients:
   - Add SABnzbd:
     - Host: `localhost` (because it shares Gluetun's network)
     - Port: `8080`
     - Category: `tv`
4. Settings → Indexers:
   - Add your indexers (requires API keys)

#### Radarr (http://localhost:7878)
1. Complete setup wizard
2. Settings → Media Management:
   - Root Folder: `/movies`
3. Settings → Download Clients:
   - Add SABnzbd:
     - Host: `localhost` (because it shares Gluetun's network)
     - Port: `8080`
     - Category: `movies`
4. Settings → Indexers:
   - Add your indexers (requires API keys)

#### Jellyseerr (http://localhost:5055)
1. Connect to Jellyfin:
   - URL: `http://jellyfin:8096`
   - Sign in with Jellyfin admin account
2. Connect to Sonarr:
   - URL: `http://gluetun:8989` (Sonarr is behind Gluetun)
   - API Key: Get from Sonarr → Settings → General
3. Connect to Radarr:
   - URL: `http://gluetun:7878` (Radarr is behind Gluetun)
   - API Key: Get from Radarr → Settings → General

## How It Works

### Download Flow
1. Request media in Jellyseerr
2. Jellyseerr sends request to Sonarr (TV) or Radarr (Movies)
3. Sonarr/Radarr search indexers for the media
4. Download sent to SABnzbd
5. SABnzbd downloads via VPN (Gluetun)
6. When complete, Sonarr/Radarr move files to media folders
7. Jellyfin detects new media and adds to library

### VPN Protection
- SABnzbd, Sonarr, and Radarr route through Gluetun (NordVPN)
- All download traffic is encrypted and anonymous
- If VPN disconnects, downloads stop automatically
- Jellyfin and Jellyseerr connect directly (no VPN needed for streaming)

## Useful Commands

```bash
# Stop all services
docker-compose down

# Restart a specific service
docker-compose restart jellyfin

# Update all images
docker-compose pull
docker-compose up -d

# View resource usage
docker stats

# Remove everything (CAUTION: This removes containers, not your data)
docker-compose down

# Full cleanup (CAUTION: This will remove all data!)
docker-compose down -v
rm -rf /Volumes/personal_folder/nas_data/
```

## Troubleshooting

### Gluetun won't start
- Check your NordVPN credentials in `.env`
- Verify you're using service credentials, not account credentials
- Check logs: `docker-compose logs gluetun`

### Sonarr/Radarr can't connect to SABnzbd
- Verify all three services are running: `docker-compose ps`
- Use `localhost:8080` as SABnzbd host (they share the same network stack)
- Check Gluetun is running: `docker-compose logs gluetun`

### Jellyfin can't find media
- Check that files exist in `/home/Auryn/nas_data/media/`
- Verify folder permissions: `ls -la /home/Auryn/nas_data/media/`
- Trigger a library scan in Jellyfin

### Can't access web interfaces
- Check services are running: `docker-compose ps`
- For Jellyfin/Jellyseerr: Use `http://localhost:PORT`
- For Sonarr/Radarr/SABnzbd (VPN services): Use `http://localhost:PORT` (ports are exposed via Gluetun)

## Security Notes

- `.env` contains sensitive credentials - never commit to version control
- A `.gitignore` file is recommended if using git
- Your VPN credentials are stored in `.env` and loaded at runtime
- All download traffic is encrypted via NordVPN

## Next Steps

1. Configure Usenet provider in SABnzbd
2. Add indexers to Sonarr and Radarr (you'll need indexer API keys)
3. Set up quality profiles in Sonarr/Radarr
4. Import existing media if you have any
5. Start requesting media through Jellyseerr!

## Support

- Jellyfin: https://jellyfin.org/docs/
- Jellyseerr: https://github.com/Fallenbagel/jellyseerr
- Sonarr: https://wiki.servarr.com/sonarr
- Radarr: https://wiki.servarr.com/radarr
- SABnzbd: https://sabnzbd.org/wiki/
- Gluetun: https://github.com/qdm12/gluetun-wiki
