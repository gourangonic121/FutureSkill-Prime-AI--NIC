# NIC RAG project setup for Windows PowerShell
# Run from the project root:
# Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
# .\setup_windows.ps1

$ErrorActionPreference = "Stop"

$PythonCommand = "python"
$VenvPath = Join-Path $PSScriptRoot ".venv"
$RequirementsPath = Join-Path $PSScriptRoot "requirements.txt"
$DocumentsPath = Join-Path $PSScriptRoot "documents"
$ChromaPath = Join-Path $PSScriptRoot "chroma_db"

$GenerationModel = "qwen2.5:1.5b"
$EmbeddingModel = "nomic-embed-text"

Write-Host "`n=== NIC RAG Assistant: Windows setup ===" -ForegroundColor Cyan

# Check Python
try {
    $pythonVersion = & $PythonCommand --version 2>&1
    Write-Host "Found $pythonVersion"
} catch {
    throw "Python was not found. Install Python 3.10+ and enable Add Python to PATH."
}

# Check required project files
if (-not (Test-Path $RequirementsPath)) {
    throw "requirements.txt was not found in the project directory."
}
if (-not (Test-Path $DocumentsPath)) {
    Write-Warning "documents folder was not found. Create it and add the two policy text files."
} else {
    $gfr = Join-Path $DocumentsPath "gfr_procurement_rules.txt"
    $sop = Join-Path $DocumentsPath "eoffice_sop_manual.txt"
    if (-not (Test-Path $gfr)) { Write-Warning "Missing: documents\gfr_procurement_rules.txt" }
    if (-not (Test-Path $sop)) { Write-Warning "Missing: documents\eoffice_sop_manual.txt" }
}

# Create and prepare virtual environment
if (-not (Test-Path $VenvPath)) {
    Write-Host "`nCreating Python virtual environment..."
    & $PythonCommand -m venv $VenvPath
}

$VenvPython = Join-Path $VenvPath "Scripts\python.exe"
$VenvPip = Join-Path $VenvPath "Scripts\pip.exe"

Write-Host "`nUpgrading pip..."
& $VenvPython -m pip install --upgrade pip

Write-Host "`nInstalling Python requirements..."
& $VenvPython -m pip install -r $RequirementsPath

# Check Ollama command
$ollamaCommand = Get-Command ollama -ErrorAction SilentlyContinue
if (-not $ollamaCommand) {
    throw "Ollama command was not found. Install Ollama for Windows, restart PowerShell, and run this script again."
}

# Check Ollama server; attempt to start it if it is not responding
$ollamaReady = $false
try {
    $null = Invoke-RestMethod -Uri "http://localhost:11434" -TimeoutSec 3
    $ollamaReady = $true
} catch {
    Write-Host "`nOllama server is not responding. Attempting to start 'ollama serve'..."
    Start-Process -FilePath $ollamaCommand.Source -ArgumentList "serve" -WindowStyle Hidden
    for ($i = 0; $i -lt 15; $i++) {
        Start-Sleep -Seconds 2
        try {
            $null = Invoke-RestMethod -Uri "http://localhost:11434" -TimeoutSec 3
            $ollamaReady = $true
            break
        } catch {}
    }
}

if (-not $ollamaReady) {
    throw "Could not connect to Ollama at http://localhost:11434. Start the Ollama application and rerun this script."
}

Write-Host "`nOllama is responding."

# Pull models only if they are not already installed
$modelList = (& ollama list 2>&1 | Out-String)
if ($modelList -notmatch [regex]::Escape($GenerationModel)) {
    Write-Host "`nDownloading generation model: $GenerationModel"
    & ollama pull $GenerationModel
} else {
    Write-Host "Generation model already present: $GenerationModel"
}

$modelList = (& ollama list 2>&1 | Out-String)
if ($modelList -notmatch [regex]::Escape($EmbeddingModel)) {
    Write-Host "`nDownloading embedding model: $EmbeddingModel"
    & ollama pull $EmbeddingModel
} else {
    Write-Host "Embedding model already present: $EmbeddingModel"
}

# Create working directories
New-Item -ItemType Directory -Force -Path $ChromaPath | Out-Null

Write-Host "`n=== Setup completed ===" -ForegroundColor Green
Write-Host "Activate environment with:"
Write-Host "  .\.venv\Scripts\Activate.ps1"
Write-Host "Start Jupyter with:"
Write-Host "  jupyter notebook"
Write-Host "`nOpen your assignment notebook and run its cells from top to bottom."
