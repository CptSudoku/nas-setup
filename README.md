# NAS Media Server Setup

A complete media server stack with Jellyfin, automated downloads, and VPN protection.

## Services

| Service | Port | Description | VPN Protected |
|---------|------|-------------|---------------|
| Jellyfin | 8096 | Media server and streaming | No |
| Jellyseerr | 5055 | Media request management | No |
| Prowlarr | 9696 | Indexer manager (centralized) | No |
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

### 7. Initial Configuration (After `docker-compose up -d`)

Follow these steps **in order** after starting all containers for the first time.

#### Step 1: Jellyfin (http://localhost:8096)
1. Complete the setup wizard
2. Create admin account
3. Add media libraries:
   - Click **Add Media Library**
   - Type: **Movies** → Folder: `/media/movies`
   - Type: **Shows** → Folder: `/media/tv`
4. Configure your preferences

#### Step 2: SABnzbd (http://localhost:8080)
1. Complete the setup wizard
2. **Configure your Usenet provider** (EWEKA or Newshosting):
   - Settings → Servers → Add Server
   - Enter host, port, username, password from your provider
3. **CRITICAL: Fix download folders** (SABnzbd defaults to wrong paths):
   - Go to Settings (gear icon) → Folders tab
   - **Temporary Download Folder**: Change to `/incomplete-downloads`
   - **Completed Download Folder**: Change to `/downloads/complete`
   - **Important**: Use these exact paths, NOT `/config/Downloads/...`
   - Click **Save Changes** at the bottom
4. Settings → Categories:
   - Create category "tv" → Folder: `/downloads/complete`
   - Create category "movies" → Folder: `/downloads/complete`
5. **Test download** with legal test file (under Status):
   - Verify VPN IP is shown (NOT your real IP)

**Option 2: If you can't change paths via Web UI:**
```bash
# Stop SABnzbd
docker-compose stop sabnzbd

# Edit config file
nano /home/Auryn/nas_data/config/sabnzbd/sabnzbd.ini

# Find and change these lines:
# download_dir = /incomplete-downloads
# complete_dir = /downloads/complete

# Save (Ctrl+X, Y, Enter) and restart
docker-compose start sabnzbd
```

#### Step 3: Prowlarr (http://localhost:9696)
1. Complete setup wizard
2. **Add Applications** (Settings → Apps → Add Application):
   - Add **Sonarr**:
     - Prowlarr Server: `http://sonarr:8989`
     - API Key: Get from Sonarr → Settings → General → Security
     - Test and Save
   - Add **Radarr**:
     - Prowlarr Server: `http://radarr:7878`
     - API Key: Get from Radarr → Settings → General → Security
     - Test and Save
3. **Add Indexers** (Indexers → Add Indexer):
   - Search for "Newznab"
   - Add **NZBGeek**:
     - URL: `https://api.nzbgeek.info`
     - API Key: From your NZBGeek account
     - Test and Save
   - Add other indexers (SceneNZB, etc.)
4. Prowlarr will **automatically sync** all indexers to Sonarr and Radarr! ✨

#### Step 4: Sonarr (http://localhost:8989)
1. Complete setup wizard
2. **Settings → Media Management**:
   - Click **Add Root Folder**
   - Enter: `/tv`
   - **IMPORTANT**: Make sure it's `/tv` NOT `/downloads/complete`
   - Enable **Rename Episodes**
3. **Settings → Download Clients**:
   - Enable **Completed Download Handling** ✅
   - Click **Add Download Client** → **SABnzbd**:
     - Name: SABnzbd
     - Host: `localhost`
     - Port: `8080`
     - API Key: Get from SABnzbd → Settings → General → API Key
     - Category: `tv`
     - Test and Save
4. **Indexers**: Already added by Prowlarr (check Settings → Indexers)

#### Step 5: Radarr (http://localhost:7878)
1. Complete setup wizard
2. **Settings → Media Management**:
   - Click **Add Root Folder**
   - Enter: `/movies`
   - **CRITICAL**: Make sure it's `/movies` NOT `/downloads/complete`
   - Enable **Rename Movies**
3. **Settings → Download Clients**:
   - Enable **Completed Download Handling** ✅
   - Click **Add Download Client** → **SABnzbd**:
     - Name: SABnzbd
     - Host: `localhost`
     - Port: `8080`
     - API Key: Get from SABnzbd → Settings → General → API Key
     - Category: `movies`
     - Test and Save
4. **Indexers**: Already added by Prowlarr (check Settings → Indexers)

#### Step 6: Jellyseerr (http://localhost:5055)
1. **Connect to Jellyfin**:
   - URL: `http://jellyfin:8096`
   - Sign in with your Jellyfin admin account
   - Import Jellyfin libraries
2. **Settings → Services → Radarr**:
   - Server: `http://gluetun:7878` (or try `http://radarr:7878` if that doesn't work)
   - API Key: Get from Radarr → Settings → General → Security
   - **Default Quality Profile**: Select one (e.g., "Any", "HD-1080p")
   - **Default Root Folder**: Select `/movies` (CRITICAL!)
   - **Minimum Availability**: "Released"
   - Test and Save
3. **Settings → Services → Sonarr**:
   - Server: `http://gluetun:8989` (or try `http://sonarr:8989` if that doesn't work)
   - API Key: Get from Sonarr → Settings → General → Security
   - **Default Quality Profile**: Select one
   - **Default Root Folder**: Select `/tv` (CRITICAL!)
   - Test and Save

#### Step 7: Test the Complete Workflow
1. Go to Jellyseerr
2. Search for a popular movie (e.g., "The Matrix")
3. Click **Request**
4. Watch the workflow:
   - Check Radarr → Activity → Queue (should appear)
   - Check SABnzbd (should start downloading)
   - Wait for download to complete
   - Radarr should auto-import to `/movies/`
   - Jellyfin should show the movie (may need to scan library)

**If movies get stuck in `/downloads/complete`:**
- Verify **Completed Download Handling** is enabled in Radarr
- Check file permissions: `sudo chown -R 1000:10 /home/Auryn/nas_data/downloads/`
- Use Manual Import: Radarr → Movies → Manual Import → `/downloads/complete`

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

### Required Setup (To Make Downloads Work)

1. **Sign up for Usenet Provider** (choose one):
   - **EWEKA** (recommended): €2.50/month via promo link: https://www.eweka.nl/en/landing/promo-deal-evm-e
   - **Newshosting**: €12.95/month (faster, more reliable)

2. **Sign up for Usenet Indexer**:
   - **SceneNZB** (recommended): €15/year - Good for English/German content
   - Free alternatives: NZBGeek, DrunkenSlug, NZBFinder

3. **Configure SABnzbd**:
   - Add Usenet provider credentials
   - Download test file (SABnzbd provides legal test downloads)
   - **Verify VPN is working**: Check that SABnzbd shows your VPN IP, not your real IP
   - Look under Status → Interface Options for the IP address

4. **Configure Prowlarr** (Centralized Indexer Manager):
   - Go to http://your-nas-ip:9696
   - Settings → Apps → Add Application
   - Add Sonarr: `http://sonarr:8989` (API key from Sonarr → Settings → General)
   - Add Radarr: `http://radarr:7878` (API key from Radarr → Settings → General)
   - Indexers → Add Indexer
   - Add NZBGeek (URL: `https://api.nzbgeek.info`, API key from NZBGeek)
   - Add other indexers (SceneNZB, etc.)
   - Prowlarr will automatically sync all indexers to Sonarr and Radarr!

5. **Configure Sonarr**:
   - Add download client: SABnzbd at `localhost:8080`
   - Set up quality profiles (see German Dual Language guide below)
   - Indexers are auto-added by Prowlarr ✨

6. **Configure Radarr**:
   - Add download client: SABnzbd at `localhost:8080`
   - Set up quality profiles (see German Dual Language guide below)
   - Indexers are auto-added by Prowlarr ✨

7. **Connect Jellyseerr**:
   - Connect to Jellyfin: `http://jellyfin:8096`
   - Connect to Sonarr: `http://gluetun:8989` (via VPN)
   - Connect to Radarr: `http://gluetun:7878` (via VPN)

8. **Test the complete workflow**:
   - Request something in Jellyseerr
   - Watch it appear in Sonarr/Radarr
   - Monitor download in SABnzbd
   - See it appear in Jellyfin when complete

## Essential Resources

### Must-Read Guides

1. **Usenet Beginner Guide** (START HERE)
   - https://github.com/PCJones/usenet-guide
   - Comprehensive guide to understanding and setting up Usenet

2. **Trash Guides** (CRITICAL)
   - https://trash-guides.info/
   - Industry-standard guide for *arr suite setup
   - **File Structure**: https://trash-guides.info/File-and-Folder-Structure/
   - Quality profiles, naming conventions, best practices

3. **German Dual Language Guide**
   - https://github.com/PCJones/radarr-sonarr-german-dual-language/blob/main/GERMAN_DUAL_LANGUAGE_GUIDE_GER.md
   - How to set up quality and language profiles for German/English content

4. **Servarr Wiki**
   - https://wiki.servarr.com/
   - Official documentation for Sonarr, Radarr, and related tools
   - Active Discord community for support

### Recommended Services

**Usenet Providers:**
- EWEKA: €2.50/month (promo link above) - Cheapest option
- Newshosting: €12.95/month - Fast and reliable

**Usenet Indexers:**
- SceneNZB: €15/year - Excellent for English and German content
- NZBGeek, DrunkenSlug, NZBFinder - Free alternatives to try first

**iOS/Apple TV Apps:**
- Infuse: Native iOS/tvOS app for Jellyfin (better than official Jellyfin app)
  - Enable iCloud sync and cloud backup for smooth user switching
  - Install Jellyfin Infuse sync plugin (separate repo required)

### Optional Enhancements

**Additional *arr Suite Tools:**
- **Bazarr**: Automatic subtitle downloads
- **Readarr**: eBook/audiobook management
- **Lidarr**: Music management

**Monitoring & Management:**
- **Uptime Kuma**: Monitor all services uptime
- **Beszel**: System monitoring
- **Authentik**: SSO provider (requires reverse proxy + domain)

**Backup:**
- **Duplicacy**: Offsite backups (Hetzner, Backblaze, etc.)

## Support

- Jellyfin: https://jellyfin.org/docs/
- Jellyseerr: https://github.com/Fallenbagel/jellyseerr
- Sonarr: https://wiki.servarr.com/sonarr
- Radarr: https://wiki.servarr.com/radarr
- SABnzbd: https://sabnzbd.org/wiki/
- Gluetun: https://github.com/qdm12/gluetun-wiki
