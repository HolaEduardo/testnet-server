# Start each signer server in a new PowerShell window

# Limpiar y compilar UNA SOLA VEZ
Write-Host "🧹 Limpiando dist..."
if (Test-Path dist) { Remove-Item -Recurse -Force dist }

npm run build

Write-Host "🚀 Iniciando servidores..."

# Usar node directamente (más estable para múltiples instancias)
Start-Process powershell "-NoExit -Command `$env:WALLET_ID='agora-quorum"

Write-Host "✅ Todos los servidores iniciados"
