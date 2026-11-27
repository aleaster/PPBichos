# Script de verificación rápida del frontend (para ejecutar en la terminal de VS Code)
Write-Host "=== 1. Verificando dispositivo/emulador conectado ===" -ForegroundColor Cyan
flutter devices

Write-Host "`n=== 2. Análisis estático de lib/consolidated_reports_screen.dart ===" -ForegroundColor Cyan
flutter analyze --no-pub lib/consolidated_reports_screen.dart

Write-Host "`n=== 3. Ejecutando suite completa de pruebas Flutter ===" -ForegroundColor Cyan
flutter test --no-pub

Write-Host "`n=== 4. Integridad del respaldo base vs archivo corregido ===" -ForegroundColor Cyan
Get-FileHash .\backups\consolidated_reports_screen.dart.base.bak, .\lib\consolidated_reports_screen.dart -Algorithm SHA256 | Format-Table -AutoSize
