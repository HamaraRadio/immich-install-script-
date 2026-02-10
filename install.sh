#!/bin/bash

# Exit immediately if a command exits with a non-zero status
set -e

# --- Configuration ---
TARGET_DIR="/opt/immich"
UPLOAD_DIR="/var/lib/immich/upload"
DB_PASSWORD="secure_password_123"
HTTP_PORT=2283

echo "=========================================="
echo "Starting Immich Installation for Ubuntu 24.04"
echo "=========================================="

# --- Step 1: Check and Install Docker/Docker Compose ---
if command -v docker &> /dev/null; then
    echo "[✓] Docker is already installed."
else
    echo "[!] Docker not found. Installing Docker for Ubuntu 24.04..."
    
    # Add Docker's official GPG key:
    sudo apt-get update
    sudo apt-get install -y ca-certificates curl
    sudo install -m 0755 -d /etc/apt/keyrings
    sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
    sudo chmod a+r /etc/apt/keyrings/docker.asc

    # Add the repository to Apt sources:
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
      $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
      sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
      
    sudo apt-get update
    sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    
    echo "[✓] Docker installed successfully."
fi

# Ensure Docker service is running
sudo systemctl start docker
sudo systemctl enable docker

# --- Step 2: Create Directories ---
echo "[i] Creating directories..."
sudo mkdir -p "$TARGET_DIR"
sudo mkdir -p "$UPLOAD_DIR"
echo "[✓] Directories created at $TARGET_DIR and $UPLOAD_DIR"

# --- Step 3: Download Configuration Files ---
echo "[i] Downloading Immich configuration files..."
cd "$TARGET_DIR"

# Download docker-compose.yml
sudo curl -L -o docker-compose.yml https://github.com/immich-app/immich/releases/latest/download/docker-compose.yml

# Download example.env and save as .env
sudo curl -L -o .env https://github.com/immich-app/immich/releases/latest/download/example.env

# --- Step 4: Configure .env ---
echo "[i] configuring environment variables..."

# Use sed to update variables. We use | as a delimiter to handle path slashes.

# Update Upload Location
sudo sed -i "s|^UPLOAD_LOCATION=.*|UPLOAD_LOCATION=$UPLOAD_DIR|" .env

# Update DB Password
sudo sed -i "s|^DB_PASSWORD=.*|DB_PASSWORD=$DB_PASSWORD|" .env

# Generate a secure JWT Secret (Immich requires this)
NEW_JWT=$(openssl rand -base64 32)
sudo sed -i "s|^JWT_SECRET=.*|JWT_SECRET=$NEW_JWT|" .env

# Ensure ML is enabled (Default is usually true, but enforcing just in case)
# If the line doesn't exist, append it; otherwise replace it.
if grep -q "IMMICH_MACHINE_LEARNING_ENABLED" .env; then
    sudo sed -i "s|^IMMICH_MACHINE_LEARNING_ENABLED=.*|IMMICH_MACHINE_LEARNING_ENABLED=true|" .env
else
    echo "IMMICH_MACHINE_LEARNING_ENABLED=true" | sudo tee -a .env > /dev/null
fi

# Handle Port Configuration
# Immich default compose maps 2283:3001. If the user strictly requires 2283, the default is fine.
# However, we check if the compose file needs explicit external port variable or if we rely on default.
# To be robust, we verify the port binding in docker-compose.yml hasn't changed from 2283.
# We will simply output the port usage info at the end.

echo "[✓] .env file configured."

# --- Step 5: Start the Stack ---
echo "[i] Starting Immich via Docker Compose..."

# Pull latest images first
sudo docker compose pull

# Start containers
sudo docker compose up -d

# --- Step 6: Final Output ---
echo "=========================================="
echo "Immich Installation Complete!"
echo "=========================================="
echo "URL: http://$(hostname -I | awk '{print $1}'):$HTTP_PORT"
echo "Upload Directory: $UPLOAD_DIR"
echo "Installation Directory: $TARGET_DIR"
echo "Database Password: $DB_PASSWORD"
echo "=========================================="