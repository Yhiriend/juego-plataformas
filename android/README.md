# Keystore de depuración compartida

`debug.keystore` es la clave **de depuración** con la que se firman los APK de prueba.
Está en el repo a propósito: así todas las PCs firman igual y el teléfono acepta las
actualizaciones sin desinstalar el juego.

- Alias `androiddebugkey`, contraseña `android` (los valores estándar de depuración).
- **No es la clave de publicación.** La de Google Play (release) nunca se sube al repo.
- `tools/android.sh` la usa automáticamente (variables `GODOT_ANDROID_KEYSTORE_DEBUG_*`).
- Para el botón de Android del editor: *Editor Settings → Export → Android → Debug Keystore*
  apuntando a este archivo (usuario `androiddebugkey`, contraseña `android`).
