#!/bin/sh
sudo tailscale serve --https=443 off
sudo tailscale serve --https=5055 off
sudo tailscale serve --tcp=445 off
sudo tailscale down
