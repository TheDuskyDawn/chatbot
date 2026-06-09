#!/bin/bash
set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "=== Setting up Local Voice Chatbot in $PROJECT_DIR ==="

# Create directories
mkdir -p "$PROJECT_DIR/bin"
mkdir -p "$PROJECT_DIR/models/ollama"
mkdir -p "$PROJECT_DIR/static/audio"
mkdir -p "$PROJECT_DIR/temp"

# Activate virtual environment
if [ ! -d "$PROJECT_DIR/venv" ]; then
    echo "Creating virtual environment..."
    python3.12 -m venv "$PROJECT_DIR/venv"
fi
source "$PROJECT_DIR/venv/bin/activate"

# Upgrade pip and install dependencies
echo "Installing pip requirements..."
pip install --upgrade pip
pip install -r "$PROJECT_DIR/requirements.txt"

# Download Ollama binary if it doesn't exist
OLLAMA_BIN="$PROJECT_DIR/bin/ollama"
if [ ! -f "$OLLAMA_BIN" ]; then
    echo "Downloading Ollama Linux binary (v0.3.0)..."
    curl -L "https://github.com/ollama/ollama/releases/download/v0.3.0/ollama-linux-amd64" -o "$OLLAMA_BIN"
    chmod +x "$OLLAMA_BIN"
    echo "Ollama downloaded successfully."
else
    echo "Ollama binary already exists."
fi

# Download Piper Voice model files
PIPER_MODEL_DIR="$PROJECT_DIR/models"
ONNX_FILE="$PIPER_MODEL_DIR/en_US-hfc_female-medium.onnx"
JSON_FILE="$PIPER_MODEL_DIR/en_US-hfc_female-medium.onnx.json"

if [ ! -f "$ONNX_FILE" ]; then
    echo "Downloading Piper Voice ONNX model..."
    curl -L "https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/hfc_female/medium/en_US-hfc_female-medium.onnx" -o "$ONNX_FILE"
fi

if [ ! -f "$JSON_FILE" ]; then
    echo "Downloading Piper Voice JSON config..."
    curl -L "https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/hfc_female/medium/en_US-hfc_female-medium.onnx.json" -o "$JSON_FILE"
fi

echo "Piper voice files downloaded."

# Start local Ollama server in background to pull the model
echo "Starting local Ollama server to pull the LLM..."
export OLLAMA_MODELS="$PROJECT_DIR/models/ollama"

# Check if Ollama is already running on port 11434
if curl -s http://127.0.0.1:11434/ > /dev/null; then
    echo "An Ollama server is already running on port 11434. Using the running server."
else
    echo "Starting local Ollama background server..."
    # Start ollama serve and redirect logs
    "$OLLAMA_BIN" serve > "$PROJECT_DIR/temp/ollama.log" 2>&1 &
    OLLAMA_PID=$!
    
    # Wait for server to start
    echo "Waiting for Ollama server to initialize..."
    for i in {1..10}; do
        if curl -s http://127.0.0.1:11434/ > /dev/null; then
            echo "Ollama server started successfully."
            break
        fi
        sleep 1
    done
fi

# Pull the model
echo "Pulling llama3.2:1b model (lightweight, Meta open-source)..."
"$OLLAMA_BIN" pull llama3.2:1b

# Stop Ollama if we started it just for setup (or we can keep it running, but let's terminate it
# so the Flask server can manage it or run it on app start).
if [ -n "$OLLAMA_PID" ]; then
    echo "Stopping setup Ollama process (PID: $OLLAMA_PID)..."
    kill "$OLLAMA_PID" || true
    wait "$OLLAMA_PID" 2>/dev/null || true
fi

echo "=== Setup Complete! ==="
