# 🔧 Instrucciones para Configurar Nginx con Límites de Upload Aumentados

## 🎯 Problema

Nginx está rechazando peticiones POST a `/vaults` con payload de ~5MB porque el límite por defecto es 1MB.

## ✅ Solución: Aumentar `client_max_body_size` en Nginx

### Paso 1: Encontrar el archivo de configuración

```bash
# SSH al servidor
ssh usuario@api.popcorns.io

# Buscar archivos de configuración de nginx
ls -la /etc/nginx/sites-available/
ls -la /etc/nginx/sites-enabled/

# Ver qué archivo está activo para api.popcorns.io
sudo grep -r "api.popcorns.io" /etc/nginx/
```

### Paso 2: Editar el archivo de configuración

```bash
# Editar el archivo (reemplaza 'api.popcorns.io' con el nombre de tu archivo)
sudo nano /etc/nginx/sites-available/api.popcorns.io
# o
sudo nano /etc/nginx/sites-enabled/api.popcorns.io
```

### Paso 3: Agregar/Modificar las siguientes líneas

**IMPORTANTE:** Agrega estas líneas dentro del bloque `server { ... }`:

```nginx
server {
    listen 80;
    server_name api.popcorns.io;

    # ⬇️ AGREGAR ESTAS LÍNEAS ⬇️
    client_max_body_size 50M;          # Límite de tamaño del body (50MB)
    client_body_buffer_size 128k;     # Buffer para el body
    client_body_timeout 300s;          # Timeout para uploads (5 minutos)
    large_client_header_buffers 4 16k; # Headers grandes
    # ⬆️ FIN DE LÍNEAS A AGREGAR ⬆️

    location / {
        proxy_pass http://localhost:4000;
        
        # ⬇️ AGREGAR ESTAS LÍNEAS DENTRO DE location / ⬇️
        proxy_buffering off;            # Desactivar buffering para uploads
        proxy_request_buffering off;    # Desactivar buffering de requests
        
        # Timeouts aumentados
        proxy_connect_timeout 300s;
        proxy_send_timeout 300s;
        proxy_read_timeout 300s;
        # ⬆️ FIN DE LÍNEAS A AGREGAR ⬆️
        
        # ... resto de configuración ...
    }
}
```

### Paso 4: Si usas HTTPS (puerto 443)

Repite los mismos cambios en el bloque `server { listen 443 ssl; ... }`:

```nginx
server {
    listen 443 ssl http2;
    server_name api.popcorns.io;

    # ⬇️ AGREGAR LAS MISMAS LÍNEAS ⬇️
    client_max_body_size 50M;
    client_body_buffer_size 128k;
    client_body_timeout 300s;
    large_client_header_buffers 4 16k;
    # ⬆️ ⬆️ ⬆️

    location / {
        proxy_pass http://localhost:4000;
        
        # ⬇️ AGREGAR LAS MISMAS LÍNEAS ⬇️
        proxy_buffering off;
        proxy_request_buffering off;
        proxy_connect_timeout 300s;
        proxy_send_timeout 300s;
        proxy_read_timeout 300s;
        # ⬆️ ⬆️ ⬆️
        
        # ... resto de configuración ...
    }
}
```

### Paso 5: Verificar la configuración

```bash
# Verificar que la sintaxis es correcta
sudo nginx -t
```

Deberías ver:
```
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
```

### Paso 6: Recargar Nginx

```bash
# Recargar nginx sin interrumpir conexiones activas
sudo systemctl reload nginx

# O reiniciar completamente (interrumpe conexiones)
sudo systemctl restart nginx
```

### Paso 7: Verificar que funciona

```bash
# Ver logs de nginx en tiempo real
sudo tail -f /var/log/nginx/error.log
sudo tail -f /var/log/nginx/access.log

# Probar con curl (desde el servidor)
curl -X POST http://localhost:4000/vaults \
  -H "Content-Type: application/json" \
  -d '{"test": "data"}'
```

## 🔍 Verificar la Configuración Actual

```bash
# Ver configuración actual de nginx
sudo nginx -T | grep -A 5 "client_max_body_size"

# Ver qué archivos están activos
ls -la /etc/nginx/sites-enabled/

# Ver logs de errores recientes
sudo tail -n 50 /var/log/nginx/error.log | grep -i "413\|too large"
```

## 📊 Configuración Completa de Ejemplo

Ver el archivo `nginx-config-example.conf` para una configuración completa de ejemplo.

## 🚨 Troubleshooting

### Si `nginx -t` falla:

1. **Verifica la sintaxis:**
   ```bash
   sudo nginx -t
   ```
   El error te dirá exactamente qué línea tiene problema.

2. **Verifica que no hay llaves faltantes:**
   ```bash
   sudo grep -n "{" /etc/nginx/sites-available/api.popcorns.io | wc -l
   sudo grep -n "}" /etc/nginx/sites-available/api.popcorns.io | wc -l
   ```
   Ambos números deben ser iguales.

### Si nginx no recarga:

```bash
# Ver estado de nginx
sudo systemctl status nginx

# Ver procesos de nginx
ps aux | grep nginx

# Matar procesos si es necesario (último recurso)
sudo pkill nginx
sudo systemctl start nginx
```

### Si sigue dando error 413:

1. **Verifica que el cambio se aplicó:**
   ```bash
   sudo nginx -T | grep "client_max_body_size"
   ```
   Deberías ver `client_max_body_size 50M;`

2. **Verifica que recargaste nginx:**
   ```bash
   sudo systemctl reload nginx
   ```

3. **Verifica logs:**
   ```bash
   sudo tail -f /var/log/nginx/error.log
   ```

4. **Prueba con un payload más pequeño primero:**
   - Intenta crear un vault sin imágenes
   - Si funciona, el problema es el tamaño del payload

## ✅ Checklist

- [ ] Encontré el archivo de configuración de nginx
- [ ] Agregué `client_max_body_size 50M;` en el bloque `server`
- [ ] Agregué `proxy_buffering off;` y `proxy_request_buffering off;` en `location /`
- [ ] Agregué los mismos cambios en el bloque HTTPS (si aplica)
- [ ] Verifiqué la sintaxis con `sudo nginx -t`
- [ ] Recargué nginx con `sudo systemctl reload nginx`
- [ ] Probé crear un vault y vi logs en el servidor Node.js
- [ ] No aparece más el error 413

## 🎯 Resultado Esperado

Después de estos cambios:

1. ✅ Nginx aceptará peticiones de hasta 50MB
2. ✅ Las peticiones llegarán al servidor Node.js
3. ✅ Verás logs en el servidor Node.js (prefijos `🟠 [HTTP-SERVER]`, `🔵 [EARLY-LOGGER]`, etc.)
4. ✅ El vault se creará exitosamente

## 📝 Notas Adicionales

- **50MB es suficiente** para la mayoría de casos, pero puedes aumentarlo a `100M` o `200M` si es necesario
- **`proxy_buffering off`** es importante para uploads grandes porque permite que el stream pase directamente al servidor Node.js
- **Los timeouts aumentados** (`300s`) son necesarios para uploads grandes que pueden tardar varios minutos

