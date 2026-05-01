# SECUENCIA LÓGICA: PROTOCOLO LINEAR QUORUM (SISTEMA DE 18 VOLUNTADES)

Este documento define la arquitectura definitiva de gobernanza y el flujo de consenso para operaciones de alto valor, basado en un modelo de dos etapas independientes (Maker-Checker) que suma un total de 18 voluntades activas.

---

## 1. INFRAESTRUCTURA Y ENTIDADES (POOL DE 24)

Para garantizar la seguridad, el sistema opera sobre un pool de **24 participantes potenciales** divididos en capas digitales y humanas:

### CAPA DIGITAL (Layer 2) - 8 Signers
- **4 Signers de Linear Qorum**: Validadores globales de la red.
- **4 Signers Institucionales**: Desplegados por Eva exclusivamente para el cliente.
- **Consenso Técnico**: 6 de 8 (permite falla de 1 servidor por subcapa).

### CAPAS HUMANAS (Layer 3) - 8 Individuos
- **Capa 3-A (Solicitud/Maker)**: 4 Ejecutivos habilitados para proponer. (Consenso 3 de 4).
- **Capa 3-B (Autorización/Checker)**: 4 Altos Mandos habilitados para cerrar. (Consenso 3 de 4).

### CAPA DE RECUPERACIÓN (Layer 2 - Guardianes) - 4 Servidores
- **4 Guardianes Digitales**: Ejecutan rotación de signers (Consenso 4/4). **No firman transacciones operativas.**

---

## 2. FLUJO DE GÉNESIS (LAYER 1 - EVAS)

1. **Evaluación**: 3 Instancias de Eva analizan al cliente (Riesgo/KYC).
2. **Consenso 3/3**: Las 3 Evas deben firmar para autorizar el despliegue del `DeployFactory`.
3. **Ejecución**: Eva levanta los 8 servidores institucionales y despliega los contratos core.
4. **Cierre**: Las claves de Eva se eliminan de memoria tras el deploy exitoso.

---

## 3. LÓGICA DE TRANSACCIÓN CRÍTICA (> $50,000 USD)

El movimiento de capitales no es una acción única, sino un proceso de **dos etapas independientes** en la blockchain.

### ETAPA 1: CREACIÓN / PROPOSICIÓN (MAKER)
Para que una transacción sea "Propuesta" y visible en el ledger, requiere:
- **3 de 4** Firmas Humanas de la Capa 3-A (Solicitud).
- **6 de 8** Firmas Digitales (3 Qorum + 3 Institución).
- **Subtotal**: 9 voluntades alineadas.

### ETAPA 2: VALIDACIÓN / AUTORIZACIÓN (CHECKER)
Para que la transacción "Propuesta" sea ejecutada y los fondos liberados, requiere:
- **3 de 4** Firmas Humanas de la Capa 3-B (Autorización).
- **6 de 8** Firmas Digitales (re-confirmación técnica de integridad).
- **Subtotal**: 9 voluntades adicionales.

**TOTAL FINAL: 18 voluntades confirmadas de 24 posibles.**

---

## 4. PSEUDO-CÓDIGO DE OPERACIÓN (18/24)

```python
# Requisitos por Etapa (Umbral 9/12)
UMBRAL_HUMANO = 3
UMBRAL_DIGITAL = 6

def ciclo_vida_transaccion(monto, etapa):
    if monto < 50000:
        return "EJECUCIÓN: Requiere solo 6/8 firmas digitales."

    # FASE 1: MAKER
    if etapa == "PROPOSICIÓN":
        if firmas_humanas_3A.count >= UMBRAL_HUMANO and firmas_digitales.count >= UMBRAL_DIGITAL:
            transaccion.status = "PROPUESTA" (9 firmas)
            return "ÉXITO: Transacción propuesta y bloqueada para revisión."
            
    # FASE 2: CHECKER
    if etapa == "AUTORIZACIÓN":
        if transaccion.status != "PROPUESTA":
            return "ERROR: La transacción no ha sido propuesta legalmente."
            
        if firmas_humanas_3B.count >= UMBRAL_HUMANO and firmas_digitales.count >= UMBRAL_DIGITAL:
            transaccion.status = "EJECUTADA" (9 firmas adicionales)
            return "ÉXITO: Consenso total de 18 voluntades alcanzado. Fondos liberados."

    return "FALLO: No se alcanza el consenso requerido para la etapa."
```

---

## 5. CAPA 0: RECUPERACIÓN EXTREMA
En caso de pérdida de claves digitales:
- **Bóveda Física**: Requiere firmas biométricas de **3 de 3** custodios humanos offline.
- **Acción**: Solo para restaurar guardianes o signers, **nunca** para mover dinero directamente.
