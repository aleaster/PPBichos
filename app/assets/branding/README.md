# Icono de Bichos

`beetle_icon.png` es el original del icono ilustrado, creado con imagegen a partir de una fotografía local del proyecto:

`Imagenes Bichos/Phanaeus (Notiophanaeus) haroldi/Phanaeus (Notiophanaeus) haroldi/20260807_111733.jpg`

La ilustración es una adaptación gráfica para identificar la aplicación, no una lámina de identificación taxonómica.

Los recursos de Android, iOS, macOS, Windows y web se exportan con:

```sh
python tool/export_app_icons.py
```

El script requiere Pillow y verifica tamaños y formatos. No requiere modificar dependencias de Flutter. Los recursos conservan sus nombres originales, de modo que las referencias existentes siguen siendo válidas. Se debe recompilar e instalar la aplicación para actualizar el icono en dispositivos; los APK existentes no se modificaron.
