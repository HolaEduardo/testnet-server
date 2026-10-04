# Guía de Conexión al Nodo de Red Diggitaly

Este paquete contiene todo lo necesario para conectar un nodo a la red privada de Diggitaly.

## Requisitos
- Docker y Docker Compose instalados.
- Acceso de red (IP y Puertos) al servidor principal de Diggitaly.

## Instrucciones
1. Abre el archivo `config/static-nodes.json`.
2. Reemplaza la IP `IP_DEL_SERVIDOR` por la dirección IP real que te ha proporcionado el administrador.
3. En una terminal, ejecuta:
   ```bash
   docker-compose up -d
   ```

## Verificación
Una vez iniciado, puedes consultar el estado del nodo mediante el puerto RPC (8545).
