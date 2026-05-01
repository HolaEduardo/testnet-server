# ESPECIFICACIÓN DE ROLES, SUBROLES Y GESTIÓN DE RECURSOS HUMANOS (RRHH)

Este documento detalla la estructura de permisos jerárquicos y el flujo de administración de identidades dentro del protocolo Linear Quorum.

---

## I. LA WALLET DE RECURSOS HUMANOS (RRHH ROOT)

Durante el proceso de **Génesis 0**, Eva designa una wallet específica con el rol de **Moderador de Recursos Humanos (RRHH_MODERATOR)**.

- **Poder de Moderación:** Esta wallet recibe el **Power Multisig** para interactuar con los contratos de configuración (`RolesContract`).
- **Responsabilidad:** Es la única entidad autorizada para setear, rotar o eliminar wallets asociadas a roles operativos (Layer 3) tras el deploy inicial.
- **Seguridad:** Su capacidad de acción está sujeta a las reglas del contrato master; no puede mover fondos, solo puede gestionar el "quién es quién" en la organización.

---

## II. ESTRUCTURA DE ROLES Y SUBROLES OPERATIVOS

La operación dinámica (Maker-Checker) se divide en roles estrictamente separados para evitar la colusión.

### 1. ROL: SOLICITANTE (MAKER / CREATOR)
- **Subrol: Operador Junior:** Puede crear propuestas de transferencia por montos menores (definidos por la institución).
- **Subrol: Operador Master:** Puede crear propuestas de transferencia de alto valor (> 50k) que activan el protocolo 18/24.
- **Restricción:** Un Solicitante **jamás** puede autorizar su propia creación. Su firma solo cuenta para la Etapa 1 del consenso.

### 2. ROL: AUTORIZADOR (CHECKER / VALIDATOR)
- **Subrol: Validador de Compliance:** Verifica que la transferencia cumple con las reglas de negocio y regulaciones.
- **Subrol: Dirección Ejecutiva:** Miembros del pool de 4 altos mandos necesarios para el cierre de transacciones críticas.
- **Restricción:** Suman firmas únicamente para la Etapa 2 del consenso.

---

## III. FLUJO DE GESTIÓN DINÁMICA DE TRANSACCIONES

El sistema de roles asegura que las identidades sean dinámicas y se asignen a demanda:

1. **Seteo de Contrato:** La wallet de RRHH carga el "Dicionario de Roles" en el `RolesContract`.
2. **Creación (Maker):** Un usuario con rol **Solicitante** inicia la transacción vía `TransferFactory`. Se define el pool de autorizadores válidos para esa ID de transacción específica.
3. **Validación Técnica:** Los 8 Signers Digitales (Root) verifican que el creador tiene el rol activo antes de estampar la firma digital.
4. **Cierre (Checker):** Los usuarios con rol **Autorizador** firman la transacción. El sistema verifica que estas wallets pertenecen al pool de autorizadores y que no coinciden con la wallet del solicitante.

---

## IV. MATRIX DE PERMISOS RRHH

| Entidad | Rol | Acción Permitida | Consenso Requerido para Cambio |
| :--- | :--- | :--- | :--- |
| **Billetera RRHH** | `RRHH_MODERATOR` | Setear/Rotar Solicitantes y Autorizadores | Power Multisig (Génesis) |
| **Solicitante** | `ROLE_MAKER` | Crear Propuesta | 6/8 Digital + 3/4 Humanos Solicitud |
| **Autorizador** | `ROLE_CHECKER`| Ejecutar Cierre | 6/8 Digital + 3/4 Humanos Autorización |

---

**Nota:** La wallet de RRHH es el puente entre la soberanía del protocolo (Eva) y la administración humana diaria. Sin su firma moderadora, los roles en la Layer 3 quedarían estáticos e inamovibles.
