// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "../../core/LinealQorum.sol";

/**
 * @title CLPStablecoin
 * @author NeoQuor - Lineal Qorum Finternet
 * @notice Stablecoin regulada respaldada 1:1 con Pesos Chilenos (CLP).
 *
 * MODELO DE RESPALDO:
 * - 1 CLP Token = 1 Peso Chileno en reserva bancaria fiat
 * - Mint: Solo cuando se deposita CLP fiat verificado en cuenta bancaria
 * - Burn: Solo cuando se retira CLP fiat de la cuenta bancaria
 * - Todas las operaciones requieren validación de quorum (LinealQorum)
 *
 * NOTA: El historial detallado de mint/burn vive únicamente en los eventos
 * (Minted/Burned), no en arrays de storage — consultar vía indexador off-chain
 * (logs, The Graph, etc.) en vez de mintHistory/burnHistory on-chain.
 *
 * NOTA: El cambio de firmantes/quorum pasa exclusivamente por el flujo de
 * recovery de LinealQorum (proposeRecovery → confirmRecovery → executeRecovery),
 * no existe un setRequiredSignatures directo que lo bypasee.
 */
contract LinealCoin is ERC20, LinealQorum {
    address public reserveBank;

    struct DailyVolume {
        uint256 date;
        uint256 minted;
        uint256 burned;
        mapping(address => uint256) transferred;
    }

    mapping(uint256 => DailyVolume) private _dailyVolumes;

    enum RecoveryReason { Fraud, CourtOrder, OperationalError, Other }

    // === EVENTS ===

    event Minted(address indexed to, uint256 amount, bytes32 indexed depositReference, address indexed authorizedBy, uint256 timestamp);
    event Burned(address indexed from, uint256 amount, bytes32 indexed withdrawalReference, address indexed authorizedBy, uint256 timestamp);
    event ReserveBankSet(address indexed newReserveBank);

    constructor(
        string memory name,
        string memory symbol,
        address[] memory _machines,
        uint256 _requiredMachines,
        address[] memory _institutions,
        uint256 _requiredInstitutions,
        address[] memory _humans,
        uint256 _requiredHumans,
        uint256 _recoveryQuorum
    )
    ERC20(name, symbol)
    LinealQorum(_machines, _requiredMachines, _institutions, _requiredInstitutions, _humans, _requiredHumans, _recoveryQuorum)
    {}

    function setReserveBank(address _reserveBank) external onlyMachines {
        require(reserveBank == address(0), "CLP: Reserve bank already set");
        require(_reserveBank != address(0), "CLP: Invalid reserve bank address");

        bytes32 txHash = _computeActionHash("setReserveBank", abi.encode(_reserveBank));
        if (confirmMachines(txHash, "setReserveBank")) {
            reserveBank = _reserveBank;
            emit ReserveBankSet(_reserveBank);
        }
    }

    // === MINT & BURN (BACKED BY FIAT) ===

    function mint(
        uint256 amount,
        bytes32 depositReference
    ) external onlyMachines {
        require(reserveBank != address(0), "Bank Not Linked");
        require(amount > 0, "CLP: Amount must be > 0");

        bytes32 txHash = _computeActionHash("mint", abi.encode(amount, depositReference));
        if (confirmMachines(txHash, "mint")) {
            _mint(reserveBank, amount);
            emit Minted(reserveBank, amount, depositReference, msg.sender, block.timestamp);
        }
    }

    function burn(
        uint256 amount,
        bytes32 withdrawalReference
    ) external onlySigner {
        require(reserveBank != address(0), "CLP: Invalid address");
        require(amount > 0, "CLP: Amount must be > 0");
        require(balanceOf(reserveBank) >= amount, "CLP: Insufficient balance");

        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = _dailyVolumes[today];

        bytes32 txHash = _computeActionHash("burn", abi.encode(amount, withdrawalReference));
        if (confirm(txHash, "burn")) {
            volume.burned += amount;
            _burn(reserveBank, amount);
            emit Burned(reserveBank, amount, withdrawalReference, msg.sender, block.timestamp);
        }
    }

    function transfer(address to, uint256 amount) public override returns (bool) {
        return super.transfer(to, amount);
    }

    function transferFrom(address from, address to, uint256 amount) public override returns (bool) {
        return super.transferFrom(from, to, amount);
    }

    function getCirculatingSupply() external view returns (uint256) {
        return totalSupply();
    }

    function getDailyTransferVolume(address account) external view returns (uint256) {
        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = _dailyVolumes[today];
        return volume.date == today ? volume.transferred[account] : 0;
    }

    function getDailyMintBurnVolume() external view returns (uint256 minted, uint256 burned) {
        uint256 today = block.timestamp / 1 days;
        DailyVolume storage volume = _dailyVolumes[today];
        if (volume.date == today) {
            return (volume.minted, volume.burned);
        }
        return (0, 0);
    }
}