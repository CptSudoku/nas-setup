#!/bin/sh
sudo tailscale up
sudo tailscale serve --https 443 --bg localhost:8096
sudo tailscale serve --https 5055 --bg localhost:5055
sudo tailscale serve --tcp 445 --bg tcp://localhost:445
