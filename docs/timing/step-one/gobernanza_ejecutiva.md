# ESPECIFICACIÓN DE GOBERNANZA EJECUTIVA Y SOBERANÍA (CAPA MAESTRA)

Este documento detalla el nivel de control superior que permite a la institución gestionar sus propios administradores y mantener la continuidad operativa ante cambios de personal, asegurando la independencia absoluta de Linear Quorum.

---

## I. ROL: EL PRESIDENTE (WALLET_ADMIN_INSTITUCIONAL)

El Presidente es la máxima autoridad de validación administrativa y actúa como el contrapeso final para la gestión institucional.

- **Función en el Triple Consenso:** Actúa como el **3er Autorizador** en el proceso de administración de raíz del sistema (junto a RRHH y un segundo moderador designado). Su firma es la pieza final que completa el consenso administrativo.
- **Poder de Contingencia y Soberanía:** Su firma es indispensable para autorizar la sustitución de la **Wallet de RRHH** o la rotación de cualquier rol con privilegios de administrador en el `RolesContract`.
- **Propósito:** Evitar que la billetera de Recursos Humanos sea un punto único de falla o de poder absoluto. El Presidente garantiza que cualquier cambio en la jerarquía institucional sea validado por la alta dirección.

---

## II. ROL: MESA DIRECTIVA (BOARD_ROLE)

La Mesa Directiva representa el pool de máxima jerarquía y es la encargada de la custodia política e institucional del cargo presidencial.

- **Naturaleza:** Compuesto por un pool de wallets delegadas de alto nivel (ej. Directores, Socios, Accionistas).
- **Función Singular y Crítica:** Es el único grupo con la potestad de ejecutar una **Votación Delegada** para sustituir al Presidente (`wallet_admin`).
- **Independencia:** Este proceso es estrictamente interno de la institución; RRHH no puede remover al Presidente por sí solo.

---

## III. PROTOCOLOS DE CAMBIO DE MANDO (SOBERANÍA TOTAL)

Para mantener el sistema operativo ante cualquier eventualidad con el personal directivo, se establecen dos vías de rotación:

### A. Para sustituir a RRHH (Soberanía Administrativa)
Si la billetera de RRHH debe ser cambiada (por desvinculación o compromiso de seguridad), se requiere un **Triple Consenso (3/3)** en los contratos de administración:
1.  Firma de la billetera de RRHH actual (o de la billetera de contingencia asignada en el Génesis).
2.  Firma de un Administrador de Red (Qorum / Institución).
3.  **Firma Obligatoria del Presidente (Wallet Admin).**

### B. Para sustituir al Presidente (Soberanía Ejecutiva)
Para evitar usurpación de poder, la rotación de la Presidencia sigue el protocolo de máxima seguridad:
1.  **Apertura de Votación:** La Mesa Directiva inicia un proceso de votación onchain.
2.  **Votación Delegada:** Se requiere el consenso de la Mesa Directiva (Ratio definido, ej. 3/4 o 5/7).
3.  **Ejecución:** Una vez alcanzado el quorum, el sistema habilita técnicamente el cambio de la `wallet_admin` en el root del sistema de roles.

---

## IV. MATRIX DE GOBERNANZA

| Cambio de Cargo | Autoridad que Inicia | Autoridad que Finaliza | Requisito de Consenso |
| :--- | :--- | :--- | :--- |
| **Roles Operativos (Maker/Checker)** | RRHH | El Sistema (Automático) | Firma RRHH |
| **Wallet de RRHH** | Presidente / Red | Presidente | Triple Consenso (3/3) |
| **El Presidente** | Mesa Directiva | Mesa Directiva | Votación Delegada |

---

**"La soberanía institucional reside en la capacidad de la organización para auto-regular sus mandos sin intervención de terceros."**
