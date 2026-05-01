// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "./LinealQorumBank.sol";
import "../LinealEconomicKernel.sol";

/**
 * @title  LinealQorumBankFactory
 * @notice Fábrica para crear Bancos Centrales (Tesorerías) blindados.
 *         Permite que cada institución en el simulador Bizantino tenga
 *         su propia bóveda descentralizada.
 *
 * @dev    Flujo de despliegue:
 *           1. El admin llama a createBank() → despliega LinealQorumBank.
 *           2. Los signers del Kernel aprueban kernel.registerBank(bankAddress)
 *              manualmente (requiere multisig del Kernel, no puede hacerse aquí).
 *         El mapping `pendingKernelRegistration` permite consultar qué bancos
 *         aún no han sido registrados en el Kernel.
 */
contract LinealQorumBankFactory {

    // ── Estado ────────────────────────────────────────────────────────────────

    /// @notice Administrador de la fábrica (único que puede crear bancos).
    address public admin;

    /// @notice Candidato a nuevo admin (patrón two-step para evitar typos).
    address public pendingAdmin;

    /// @notice Referencia al núcleo económico central.
    LinealEconomicKernel public immutable kernel;

    /// @notice Lista completa de bancos desplegados por esta fábrica.
    address[] public deployedBanks;

    /// @notice Previene que una institución tenga más de un banco.
    mapping(address => bool) public institutionHasBank;

    /// @notice Bancos desplegados que aún no fueron registrados en el Kernel.
    mapping(address => bool) public pendingKernelRegistration;

    // ── Eventos ───────────────────────────────────────────────────────────────

    event BankCreated(
        address indexed bankAddress,
        address indexed institutionAddress,
        address indexed creator
    );
    event AdminTransferProposed(address indexed proposed);
    event AdminTransferAccepted(address indexed newAdmin);

    // ── Modificadores ─────────────────────────────────────────────────────────

    modifier onlyAdmin() {
        require(msg.sender == admin, "Factory: not admin");
        _;
    }

    // ── Constructor ───────────────────────────────────────────────────────────

    /**
     * @param _kernel Dirección del LinealEconomicKernel ya desplegado.
     */
    constructor(address _kernel) {
        require(_kernel != address(0), "Factory: kernel is zero address");
        require(_kernel.code.length > 0,  "Factory: kernel is not a contract");

        kernel = LinealEconomicKernel(_kernel);
        admin  = msg.sender;
    }

    // ── Función principal ─────────────────────────────────────────────────────

    /**
     * @notice Despliega un nuevo Banco Multi-Activos para una institución.
     *
     * @param _signers           Guardianes MultiSig (la junta directiva).
     * @param _required          Firmas requeridas (threshold).
     * @param _guardian          Guardian de emergencia.
     * @param _zkVerifier        Verificador de pruebas Zero-Knowledge.
     * @param _institutionAddress Dirección representativa de la institución.
     * @return bankAddress       Dirección del nuevo banco desplegado.
     *
     * @dev  El banco queda en `pendingKernelRegistration` hasta que los signers
     *       del Kernel aprueben kernel.registerBank(bankAddress).
     */
    function createBank(
        address[] memory _signers,
        uint256          _required,
        address          _guardian,
        address          _zkVerifier,
        address          _institutionAddress
    ) external onlyAdmin returns (address bankAddress) {

        // ── Validaciones de entrada ───────────────────────────────────────────
        require(_signers.length > 0,                        "Factory: no signers");
        require(_required > 0,                              "Factory: required = 0");
        require(_required <= _signers.length,               "Factory: required > signers");
        require(_guardian != address(0),                    "Factory: guardian is zero");
        require(_zkVerifier != address(0),                  "Factory: zkVerifier is zero");
        require(_institutionAddress != address(0),          "Factory: institution is zero");
        require(!institutionHasBank[_institutionAddress],   "Factory: institution already has a bank");

        // Verificar que no haya signers duplicados ni address(0)
        for (uint256 i = 0; i < _signers.length; i++) {
            require(_signers[i] != address(0), "Factory: signer is zero address");
            for (uint256 j = i + 1; j < _signers.length; j++) {
                require(_signers[i] != _signers[j], "Factory: duplicate signer");
            }
        }

        // ── Despliegue ────────────────────────────────────────────────────────
        LinealQorumBank newBank = new LinealQorumBank(
            _signers,
            _required,
            _guardian,
            _zkVerifier,
            _institutionAddress
        );

        bankAddress = address(newBank);

        // ── Registro interno ──────────────────────────────────────────────────
        deployedBanks.push(bankAddress);
        institutionHasBank[_institutionAddress]   = true;
        pendingKernelRegistration[bankAddress]    = true;

        emit BankCreated(bankAddress, _institutionAddress, msg.sender);
    }

    // ── Vistas ────────────────────────────────────────────────────────────────

    /**
     * @notice Devuelve todos los bancos desplegados por esta fábrica.
     */
    function getDeployedBanks() external view returns (address[] memory) {
        return deployedBanks;
    }

    /**
     * @notice Devuelve cuántos bancos han sido desplegados.
     */
    function deployedBanksCount() external view returns (uint256) {
        return deployedBanks.length;
    }

    // ── Administración ────────────────────────────────────────────────────────

    /**
     * @notice Paso 1/2 para transferir el admin (two-step para evitar typos).
     * @param _newAdmin Dirección propuesta como nuevo admin.
     */
    function proposeAdmin(address _newAdmin) external onlyAdmin {
        require(_newAdmin != address(0), "Factory: new admin is zero");
        require(_newAdmin != admin,      "Factory: already admin");
        pendingAdmin = _newAdmin;
        emit AdminTransferProposed(_newAdmin);
    }

    /**
     * @notice Paso 2/2: el candidato acepta el rol de admin.
     */
    function acceptAdmin() external {
        require(msg.sender == pendingAdmin, "Factory: not pending admin");
        admin        = pendingAdmin;
        pendingAdmin = address(0);
        emit AdminTransferAccepted(admin);
    }

    /**
     * @notice Marca un banco como registrado en el Kernel (llamar después de
     *         que kernel.registerBank() sea aprobado por el multisig del Kernel).
     * @dev    Cualquiera puede llamar esta función; solo actualiza el flag local.
     *         La fuente de verdad es el propio Kernel — esta función es solo
     *         informativa para el estado interno de la Factory.
     */
    function acknowledgeKernelRegistration(address _bank) external {
        require(pendingKernelRegistration[_bank], "Factory: bank not pending or already acknowledged");
        require(kernel.officialBanks(_bank),      "Factory: bank not yet registered in Kernel");
        pendingKernelRegistration[_bank] = false;
    }
}
