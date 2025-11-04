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

## Quick Setup Guide

> **🚀 NEW: Automated Setup!** Most configuration is now automated. You only need to fill in the `.env` file and run one script!

### Step 1: Prerequisites

Run the included setup script to create directories and configure permissions:

```bash
./setup-permissions.sh
```

This will:
- Create the directory structure on your server
- Set up proper file permissions (PUID/PGID)
- Add your user to the docker group if needed

**Important:** If the script adds you to the docker group, log out and back in for changes to take effect:

```bash
exit
# Then SSH back in
ssh Auryn@your-nas-ip
```

### Step 2: Configure Environment Variables

Edit the `.env` file and fill in your credentials:

```bash
nano .env
```

**Required Configuration:**

```bash
# =============================================================================
# Data Path - Change if you want a different location
# =============================================================================
DATA_PATH=/home/Auryn/nas_data

# =============================================================================
# NordVPN Service Credentials (REQUIRED)
# =============================================================================
# Get from: https://my.nordaccount.com/dashboard/nordvpn/
# Click "Set up NordVPN manually" → "Service credentials"
NORDVPN_SERVICE_USERNAME=your_service_username
NORDVPN_SERVICE_PASSWORD=your_service_password

# =============================================================================
# Usenet Provider Credentials (REQUIRED for downloads to work)
# =============================================================================
SABNZBD_USENET_HOST=eunews.frugalusenet.com  # Your provider's hostname
SABNZBD_USENET_PORT=563                       # Usually 563 (SSL) or 119
SABNZBD_USENET_USER=your_usenet_username
SABNZBD_USENET_PASS=your_usenet_password

# =============================================================================
# Indexer Credentials (OPTIONAL - can add manually later)
# =============================================================================
NZBGEEK_ENABLED=true
NZBGEEK_API_KEY=your_api_key
NZBGEEK_USERNAME=your_username

# =============================================================================
# System Configuration (Optional - defaults should work)
# =============================================================================
PUID=1000
PGID=10
TZ=Europe/London
SERVER_IP=192.168.1.100  # Change to your server's IP
```

**Notes:**
- **NordVPN credentials**: Use Service Credentials (NOT access token or account login)
- **Usenet provider**: Sign up for a Usenet provider like EWEKA (€2.50/month) or Newshosting
- **Indexers**: Get free accounts at NZBGeek, DrunkenSlug, or paid SceneNZB (€15/year)
- Don't have credentials yet? See "Required Setup" section below

### Step 3: Start Services

```bash
# Start all services in the background
docker-compose up -d

# View logs to monitor startup
docker-compose logs -f

# Check that all services are healthy (wait ~30 seconds)
docker-compose ps
```

### Step 4: Automated Configuration

Once all services are healthy (check with `docker-compose ps`), run the automated configuration script:

```bash
./configure-services.sh
```

This script will automatically:
- ✅ Configure SABnzbd with your Usenet provider
- ✅ Extract API keys from all services
- ✅ Connect Prowlarr to Sonarr and Radarr
- ✅ Connect Sonarr and Radarr to SABnzbd
- ✅ Add root folders (/tv, /movies) to Sonarr and Radarr
- ✅ Add NZBGeek indexer to Prowlarr (if configured in .env)
- ✅ Sync indexers to Sonarr and Radarr automatically

**Progress output example:**
```
========================================
Waiting for Services
========================================
ℹ Waiting for Gluetun/VPN to be ready...
✓ Gluetun/VPN is ready!
✓ SABnzbd is ready!
✓ Sonarr is ready!
...
========================================
Step 3: Add Sonarr Root Folder
========================================
✓ Sonarr root folder added successfully
...
✓ Automated configuration complete!
```

### Step 5: Manual Setup (Only 2 Steps!)

The automation script handles most configuration, but these steps still require manual setup:

#### 1. Jellyfin Setup (http://localhost:8096)
- Complete the initial setup wizard
- Create admin account
- Add media libraries:
  - **Movies**: `/media/movies`
  - **TV Shows**: `/media/tv`

#### 2. Jellyseerr Setup (http://localhost:5055) - Optional
- Connect to Jellyfin: `http://jellyfin:8096`
- Sign in with your Jellyfin admin account
- Import Jellyfin libraries
- Connections to Sonarr/Radarr are already configured by automation script

### Step 6: Test the Workflow

1. Open Jellyseerr (http://localhost:5055)
2. Search for a popular movie or TV show
3. Click **Request**
4. Monitor the download:
   - Check SABnzbd: http://localhost:8080 (should start downloading)
   - Check Radarr/Sonarr: Should show in Activity → Queue
   - Wait for completion
   - Media should auto-import to `/movies/` or `/tv/`
   - Jellyfin should detect it (scan library if needed)

**🎉 Setup complete!**

---

## Advanced Configuration (Optional)

### Verify VPN Connection

Check that Gluetun connected successfully:

```bash
docker-compose logs gluetun | grep "ip"
```

You should see your VPN IP address, not your real IP.

### Change VPN Server Location

Edit `docker-compose.yaml`:

```yaml
gluetun:
  environment:
    - SERVER_COUNTRIES=Netherlands  # Change to your preferred country
```

Available countries: https://github.com/qdm12/gluetun-wiki/blob/main/setup/providers/nordvpn.md

### Add Additional Indexers

Even with automation, you may want to add more indexers manually:

1. Go to Prowlarr: http://localhost:9696
2. Indexers → Add Indexer
3. Search for your indexer (NZBFinder, DrunkenSlug, etc.)
4. Enter API key and test
5. Save - it will automatically sync to Sonarr and Radarr!

---

## What Changed? (Automated vs Manual)

**Previously (Manual - 7 steps):**
1. ❌ Manually configure SABnzbd Usenet provider in web UI
2. ❌ Manually copy-paste API keys between services
3. ❌ Manually add Prowlarr → Sonarr connection
4. ❌ Manually add Prowlarr → Radarr connection
5. ❌ Manually add Sonarr → SABnzbd download client
6. ❌ Manually add Radarr → SABnzbd download client
7. ❌ Manually add root folders to Sonarr/Radarr

**Now (Automated - 1 command):**
- ✅ All the above configured automatically with `./configure-services.sh`
- ⏱️ **Saves ~30-45 minutes of manual configuration**

**Still Manual (Can't be automated):**
- Jellyfin admin account creation (security requirement)
- Jellyfin library setup (user preference)
- External service credentials (Usenet, indexers, VPN)

---

## Old Manual Setup Instructions

<details>
<summary>Click here if you want to set up everything manually (not recommended)</summary>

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

</details>
